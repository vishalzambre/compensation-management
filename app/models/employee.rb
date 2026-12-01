class Employee < ApplicationRecord
  include MoneyStrings

  STATUSES = %w[active on_leave terminated].freeze

  belongs_to :department
  belongs_to :designation
  belongs_to :country, foreign_key: :country_code, primary_key: :code
  has_many :compensation_records, dependent: :restrict_with_exception

  validates :employee_code, :first_name, :last_name, :email, :joined_on, presence: true
  validates :employee_code, :email, uniqueness: { case_sensitive: false }
  validates :status, inclusion: { in: STATUSES }
  validate :employee_code_is_immutable, on: :update

  # Creates the person and, when compensation attributes are present, their first pay record.
  #
  # @param attributes [Hash] identity fields, with an optional :compensation hash
  # @param actor [User] HR manager credited on the audit log and the pay record
  # @return [Employee]
  def self.create_with_optional_compensation!(attributes, actor:)
    attributes = attributes.symbolize_keys
    compensation = attributes.delete(:compensation)
    transaction do
      employee = create!(attributes)
      AuditLog.record!(
        actor: actor,
        action: "employee.created",
        record: employee,
        employee: employee,
        changeset: employee.identity_changeset(from: nil)
      )
      employee.revise_compensation!(compensation, actor: actor) if compensation.present?
      employee
    end
  end

  # Appends a pay record and closes the previous open window on the new effective date.
  #
  # The effective date must be strictly after every existing record. Historical windows
  # are not spliced. Hourly rows store their own weekly hours and weeks per year.
  #
  # @param attributes [Hash] amount, currency_code, pay_frequency, factors, effective_on
  # @param actor [User]
  # @return [Hash] :record is the new CompensationRecord, :superseded is the closed record or nil
  # @raise [ActiveRecord::RecordInvalid] when the date is not later than the latest record, or the rate is invalid
  def revise_compensation!(attributes, actor:)
    transaction do
      lock!
      latest = compensation_records.order(effective_on: :desc).first
      effective_on = parse_effective_on(attributes[:effective_on] || attributes["effective_on"])
      if latest && effective_on <= latest.effective_on
        errors.add(:effective_on, "must be after #{latest.effective_on.iso8601}")
        raise ActiveRecord::RecordInvalid, self
      end

      previous_end = latest ? latest.superseded_on : :none
      latest&.update!(superseded_on: effective_on)
      record = compensation_records.create!(attributes.merge(created_by: actor))
      record.reload
      AuditLog.record!(
        actor: actor,
        action: "compensation.revised",
        record: record,
        employee: self,
        changeset: revision_changeset(record, previous_end, effective_on)
      )
      { record: record, superseded: latest }
    end
  end

  # Corrects the contracted rate on an existing row without moving its effective window.
  #
  # @param record [CompensationRecord] row belonging to this employee
  # @param attributes [Hash] amount, currency_code, pay_frequency, weekly_hours, weeks_per_year
  # @param actor [User]
  # @return [CompensationRecord]
  def correct_compensation!(record, attributes, actor:)
    transaction do
      lock!
      raise ActiveRecord::RecordNotFound unless compensation_records.exists?(record.id)

      before = record.snapshot
      record.update!(attributes)
      record.reload
      AuditLog.record!(
        actor: actor,
        action: "compensation.corrected",
        record: record,
        employee: self,
        changeset: correction_changeset(before, record.snapshot)
      )
      record
    end
  end

  # Updates organization and identity fields and writes an audit row.
  #
  # Employee code is not accepted. Pay is unchanged.
  #
  # @param attributes [Hash]
  # @param actor [User]
  # @return [Employee]
  def update_identity!(attributes, actor:)
    transaction do
      before = identity_values
      update!(attributes)
      AuditLog.record!(
        actor: actor,
        action: "employee.updated",
        record: self,
        employee: self,
        changeset: identity_changeset(from: before).select { |_key, (was, now)| was != now }
      )
      self
    end
  end

  def identity_values
    {
      "employee_code" => employee_code,
      "first_name" => first_name,
      "last_name" => last_name,
      "email" => email,
      "department_id" => department_id,
      "designation_id" => designation_id,
      "country_code" => country_code,
      "joined_on" => joined_on&.iso8601,
      "status" => status
    }
  end

  def identity_changeset(from:)
    fields = {
      "employee_code" => employee_code,
      "first_name" => first_name,
      "last_name" => last_name,
      "email" => email,
      "department_id" => department_id,
      "designation_id" => designation_id,
      "country_code" => country_code,
      "joined_on" => joined_on&.iso8601,
      "status" => status
    }
    fields.to_h { |key, value| [ key, [ from&.[](key), value ] ] }
  end

  private

  def parse_effective_on(value)
    value.is_a?(Date) ? value : Date.iso8601(value.to_s)
  end

  def employee_code_is_immutable
    return unless employee_code_changed?

    errors.add(:employee_code, "cannot be changed")
  end

  def revision_changeset(record, previous_end, effective_on)
    changeset = {
      "amount" => [ nil, money_string(record.amount) ],
      "currency" => [ nil, record.currency_code ],
      "pay_frequency" => [ nil, record.pay_frequency ],
      "annual_amount" => [ nil, money_string(record.annual_amount) ],
      "effective_on" => [ nil, record.effective_on.iso8601 ]
    }
    if effective_on && previous_end != :none
      changeset["previous_superseded_on"] = [ previous_end&.iso8601, effective_on.iso8601 ]
    end
    changeset
  end

  def correction_changeset(before, after)
    after.each_with_object({}) do |(key, value), diff|
      diff[key] = [ before[key], value ] if before[key] != value
    end
  end
end

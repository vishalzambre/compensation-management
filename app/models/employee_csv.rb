require "csv"

# Imports and exports employees with the compensation in force on a date.
#
# Import checks every row before writing. Valid rows are saved in batches of 500.
# An invalid row does not roll back valid rows. annual_amount is calculated by the
# database and is never taken from the file.
class EmployeeCsv
  IMPORT_HEADERS = %w[
    employee_code first_name last_name email department designation country_code joined_on status
    amount currency pay_frequency weekly_hours weeks_per_year effective_on
  ].freeze
  EXPORT_HEADERS = %w[
    employee_code first_name last_name email department designation country_code joined_on status
    amount currency pay_frequency weekly_hours weeks_per_year annual_amount effective_on superseded_on
  ].freeze

  def self.import(text, actor:)
    new(actor).import(text)
  end

  def self.export(query)
    new(nil).export(query)
  end

  def initialize(actor)
    @actor = actor
  end

  def import(text)
    table = CSV.parse(text, headers: true)
    missing = IMPORT_HEADERS - table.headers.to_a
    raise ArgumentError, "Missing columns: #{missing.join(', ')}" if missing.any?

    prepared = []
    errors = []
    table.each_with_index do |row, index|
      item, messages = prepare(row)
      if messages.any?
        errors << { row: index + 1, messages: messages }
      else
        prepared << item
      end
    end

    created = 0
    updated = 0
    prepared.each_slice(500) do |batch|
      Employee.transaction do
        batch.each do |item|
          if item[:employee].new_record?
            item[:employee].save!
            AuditLog.record!(actor: @actor, action: "employee.created", record: item[:employee], employee: item[:employee], changeset: item[:employee].identity_changeset(from: nil))
            created += 1
          else
            item[:employee].update_identity!(item[:identity], actor: @actor)
            updated += 1
          end
          item[:employee].revise_compensation!(item[:compensation], actor: @actor) if item[:compensation]
        end
      end
    end

    { created: created, updated: updated, failed: errors.size, errors: errors.first(100) }
  end

  def export(query)
    Enumerator.new do |output|
      output << CSV.generate_line(EXPORT_HEADERS)
      query.relation.except(:order).in_batches(of: 500) do |batch|
        employees = Employee.where(id: batch.select(:id)).includes(:department, :designation).order(:employee_code).to_a
        compensations = query.compensations_for(employees)
        employees.each do |employee|
          compensation = compensations[employee.id]
          output << CSV.generate_line([
            employee.employee_code,
            employee.first_name,
            employee.last_name,
            employee.email,
            employee.department.name,
            employee.designation.name,
            employee.country_code,
            employee.joined_on.iso8601,
            employee.status,
            compensation && format("%.4f", compensation.amount),
            compensation&.currency_code,
            compensation&.pay_frequency,
            compensation&.weekly_hours,
            compensation&.weeks_per_year,
            compensation && format("%.4f", compensation.annual_amount),
            compensation&.effective_on&.iso8601,
            compensation&.superseded_on&.iso8601
          ])
        end
      end
    end
  end

  private

  def prepare(row)
    messages = []
    department = Department.find_by(name: row["department"])
    designation = Designation.find_by(name: row["designation"])
    country = Country.find_by(code: row["country_code"])
    messages << "department is unknown" if department.nil?
    messages << "designation is unknown" if designation.nil?
    messages << "country is unknown" if country.nil?
    messages << "status is invalid" unless Employee::STATUSES.include?(row["status"])
    messages << "employee_code is missing" if row["employee_code"].blank?

    compensation = compensation_from(row, messages)
    return [ nil, messages ] if messages.any?

    employee = Employee.find_by(employee_code: row["employee_code"]) || Employee.new(employee_code: row["employee_code"])
    identity = {
      first_name: row["first_name"],
      last_name: row["last_name"],
      email: row["email"],
      department: department,
      designation: designation,
      country: country,
      joined_on: row["joined_on"],
      status: row["status"]
    }
    if employee.new_record?
      employee.assign_attributes(identity)
      messages.concat(employee.errors.full_messages) unless employee.valid?
    end
    if compensation && employee.persisted?
      latest = employee.compensation_records.maximum(:effective_on)
      messages << "effective_on must be after the latest compensation" if latest && compensation[:effective_on] <= latest
    end
    if compensation && messages.empty?
      draft = CompensationRecord.new(compensation.merge(created_by: @actor, employee: employee))
      messages.concat(draft.errors.full_messages) unless draft.valid?
      employee.association(:compensation_records).reset
    end
    [ { employee: employee, identity: identity, compensation: compensation }, messages ]
  end

  def compensation_from(row, messages)
    return if row["amount"].blank?

    currency = Currency.find_by(code: row["currency"])
    messages << "currency is not a known ISO code" if currency.nil?
    unless CompensationRecord::PAY_FREQUENCIES.include?(row["pay_frequency"])
      messages << "pay_frequency must be annual, monthly, or hourly"
    end
    effective_on = parse_date(row["effective_on"], messages)
    return if messages.any?

    {
      amount: row["amount"],
      currency_code: row["currency"],
      pay_frequency: row["pay_frequency"],
      weekly_hours: row["weekly_hours"].presence,
      weeks_per_year: row["weeks_per_year"].presence,
      effective_on: effective_on
    }
  end

  def parse_date(value, messages)
    Date.iso8601(value.to_s)
  rescue Date::Error
    messages << "effective_on is invalid"
    nil
  end
end

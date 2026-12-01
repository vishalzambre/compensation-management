class CompensationRecord < ApplicationRecord
  include MoneyStrings

  PAY_FREQUENCIES = %w[annual monthly hourly].freeze

  belongs_to :employee
  belongs_to :currency, foreign_key: :currency_code, primary_key: :code
  belongs_to :created_by, class_name: "User"

  attr_readonly :annual_amount

  validates :amount, numericality: { greater_than: 0 }
  validates :pay_frequency, inclusion: { in: PAY_FREQUENCIES }
  validates :effective_on, presence: true
  validate :frequency_factors
  validate :ordered_window

  before_validation :apply_hourly_default_weeks, on: :create

  scope :in_force_on, ->(date) {
    where("effective_on <= ? AND (superseded_on IS NULL OR superseded_on > ?)", date, date)
  }

  def snapshot
    {
      "amount" => money_string(amount),
      "currency" => currency_code,
      "pay_frequency" => pay_frequency,
      "weekly_hours" => weekly_hours&.to_s("F"),
      "weeks_per_year" => weeks_per_year&.to_s("F"),
      "annual_amount" => money_string(annual_amount),
      "effective_on" => effective_on&.iso8601,
      "superseded_on" => superseded_on&.iso8601
    }
  end

  private

  def apply_hourly_default_weeks
    return unless pay_frequency == "hourly" && weeks_per_year.blank?

    self.weeks_per_year = OrganizationSetting.current.default_weeks_per_year
  end

  def frequency_factors
    if pay_frequency == "hourly"
      errors.add(:weekly_hours, "is required when pay frequency is hourly") if weekly_hours.blank?
      errors.add(:weeks_per_year, "is required when pay frequency is hourly") if weeks_per_year.blank?
      if weekly_hours.present? && (weekly_hours <= 0 || weekly_hours > 80)
        errors.add(:weekly_hours, "must be greater than 0 and at most 80")
      end
      if weeks_per_year.present? && (weeks_per_year < 1 || weeks_per_year > 52)
        errors.add(:weeks_per_year, "must be between 1 and 52")
      end
    elsif PAY_FREQUENCIES.include?(pay_frequency)
      errors.add(:weekly_hours, "must be blank unless pay frequency is hourly") if weekly_hours.present?
      errors.add(:weeks_per_year, "must be blank unless pay frequency is hourly") if weeks_per_year.present?
    end
  end

  def ordered_window
    return if superseded_on.blank? || effective_on.blank?
    return if superseded_on > effective_on

    errors.add(:superseded_on, "must be after the effective date")
  end
end

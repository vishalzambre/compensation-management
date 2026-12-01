class OrganizationSetting < ApplicationRecord
  belongs_to :reporting_currency_record, class_name: "Currency", foreign_key: :reporting_currency, primary_key: :code

  validates :reporting_currency, :default_weeks_per_year, :default_weekly_hours, presence: true

  def self.current
    find(1)
  end
end

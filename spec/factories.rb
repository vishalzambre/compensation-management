FactoryBot.define do
  factory :user do
    name { "HR Manager" }
    sequence(:email) { |n| "hr#{n}@acme.test" }
    password { "password123" }
    role { "hr_manager" }
  end

  factory :currency do
    code { "USD" }
    name { "US Dollar" }
    minor_unit_exponent { 2 }

    initialize_with { Currency.find_or_create_by!(code: code) { |currency| currency.assign_attributes(name: name, minor_unit_exponent: minor_unit_exponent) } }
  end

  factory :country do
    code { "US" }
    name { "United States" }
    association :default_currency, factory: :currency

    initialize_with { Country.find_or_create_by!(code: code) { |country| country.assign_attributes(name: name, default_currency: default_currency) } }
  end

  factory :department do
    sequence(:name) { |n| "Department #{n}" }
  end

  factory :designation do
    sequence(:name) { |n| "Designation #{n}" }
  end

  factory :organization_setting do
    id { 1 }
    reporting_currency { "USD" }
    default_weeks_per_year { "52.00" }
    default_weekly_hours { "40.00" }

    before(:create) do |setting|
      Currency.find_or_create_by!(code: setting.reporting_currency) do |currency|
        currency.name = "US Dollar"
        currency.minor_unit_exponent = 2
      end
    end

    initialize_with { OrganizationSetting.find_by(id: 1) || OrganizationSetting.new(attributes) }
  end

  factory :employee do
    sequence(:employee_code) { |n| format("ACME-%06d", n) }
    first_name { "Ada" }
    sequence(:last_name) { |n| "Lovelace #{n}" }
    sequence(:email) { |n| "ada#{n}@acme.test" }
    association :department
    association :designation
    association :country
    joined_on { Date.new(2022, 4, 1) }
    status { "active" }
  end

  factory :compensation_record do
    association :employee
    association :currency
    amount { "180000.0000" }
    pay_frequency { "annual" }
    weekly_hours { nil }
    weeks_per_year { nil }
    effective_on { Date.new(2024, 1, 1) }
    superseded_on { nil }
    association :created_by, factory: :user
  end

  factory :exchange_rate do
    association :base_currency_record, factory: :currency
    association :quote_currency_record, factory: :currency
    rate { "1.0" }
    as_of { Date.new(2026, 12, 1) }
    source { "manual" }
    association :created_by, factory: :user
  end
end

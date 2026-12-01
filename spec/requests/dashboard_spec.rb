require "rails_helper"

RSpec.describe "Currency report" do
  def sign_in_hr
    user = create(:user, password: "password123")
    post "/api/v1/session", params: { email: user.email, password: "password123" }, as: :json
    user
  end

  def add_currency(code, name, exponent)
    create(:currency, code: code, name: name, minor_unit_exponent: exponent)
  end

  def add_person(actor, currency:, amount:, frequency:, status: "active", future: nil)
    employee = create(:employee, status: status)
    create(:compensation_record, employee: employee, created_by: actor, currency: Currency.find(currency), amount: amount, pay_frequency: frequency, effective_on: Date.new(2024, 1, 1))
    return unless future

    employee.revise_compensation!(
      { amount: future, currency_code: currency, pay_frequency: frequency, effective_on: Date.new(2027, 1, 1) },
      actor: actor
    )
  end

  it "reports each currency separately and converts with the stored rates" do
    actor = sign_in_hr
    create(:organization_setting)
    add_currency("INR", "Indian Rupee", 2)
    add_currency("JPY", "Japanese Yen", 0)
    usd = Currency.find("USD")
    create(:exchange_rate, base_currency_record: usd, quote_currency_record: usd, rate: "1", as_of: Date.new(2026, 12, 1), source: "seed", created_by: actor)
    create(:exchange_rate, base_currency_record: usd, quote_currency_record: Currency.find("INR"), rate: "0.012", as_of: Date.new(2026, 12, 1), source: "seed", created_by: actor)
    create(:exchange_rate, base_currency_record: usd, quote_currency_record: Currency.find("JPY"), rate: "0.0067", as_of: Date.new(2026, 12, 1), source: "seed", created_by: actor)

    add_person(actor, currency: "USD", amount: "180000.0000", frequency: "annual", future: "200000.0000")
    add_person(actor, currency: "INR", amount: "100000.5000", frequency: "monthly")
    add_person(actor, currency: "JPY", amount: "5000000.0000", frequency: "annual")
    create(:employee, status: "active")
    add_person(actor, currency: "USD", amount: "999999.0000", frequency: "annual", status: "terminated")

    get "/api/v1/dashboard", params: { as_of: "2026-12-01" }, as: :json

    expect(response).to have_http_status(:ok)
    data = json["data"]
    expect(data["headcount"]).to include("active" => 4, "terminated" => 1)
    expect(data["missing_compensation_count"]).to eq(1)
    expect(data["native_totals"]).to eq([
      { "currency" => "INR", "employee_count" => 1, "total_annual" => "1200006.0000", "average_annual" => "1200006.0000", "median_annual" => "1200006.0000" },
      { "currency" => "JPY", "employee_count" => 1, "total_annual" => "5000000.0000", "average_annual" => "5000000.0000", "median_annual" => "5000000.0000" },
      { "currency" => "USD", "employee_count" => 1, "total_annual" => "180000.0000", "average_annual" => "180000.0000", "median_annual" => "180000.0000" }
    ])
    expect(data["reporting_total"]).to include(
      "currency" => "USD",
      "total_annual" => "227900.0720",
      "included_count" => 3,
      "excluded_count" => 0,
      "methodology" => CompensationReport::METHODOLOGY
    )
    expect(data).not_to have_key("total_annual_compensation")
  end

  it "excludes a currency that has no rate from the reporting total" do
    actor = sign_in_hr
    create(:organization_setting)
    add_currency("INR", "Indian Rupee", 2)
    add_currency("JPY", "Japanese Yen", 0)
    usd = Currency.find("USD")
    create(:exchange_rate, base_currency_record: usd, quote_currency_record: usd, rate: "1", as_of: Date.new(2026, 12, 1), source: "seed", created_by: actor)
    create(:exchange_rate, base_currency_record: usd, quote_currency_record: Currency.find("JPY"), rate: "0.0067", as_of: Date.new(2026, 12, 1), source: "seed", created_by: actor)
    add_person(actor, currency: "USD", amount: "180000.0000", frequency: "annual")
    add_person(actor, currency: "INR", amount: "100000.5000", frequency: "monthly")
    add_person(actor, currency: "JPY", amount: "5000000.0000", frequency: "annual")

    get "/api/v1/dashboard", params: { as_of: "2026-12-01" }, as: :json

    expect(json.dig("data", "reporting_total", "total_annual")).to eq("213500.0000")
    expect(json.dig("data", "reporting_total", "excluded_count")).to eq(1)
    expect(json.dig("data", "native_totals").map { |row| row["currency"] }).to eq(%w[INR JPY USD])
  end

  it "uses the interpolated median inside one currency" do
    actor = sign_in_hr
    create(:organization_setting)
    usd = Currency.find("USD")
    create(:exchange_rate, base_currency_record: usd, quote_currency_record: usd, rate: "1", as_of: Date.new(2026, 12, 1), source: "seed", created_by: actor)
    add_person(actor, currency: "USD", amount: "100.0000", frequency: "annual")
    add_person(actor, currency: "USD", amount: "200.0000", frequency: "annual")

    get "/api/v1/dashboard", params: { as_of: "2026-12-01" }, as: :json

    expect(json.dig("data", "native_totals", 0, "median_annual")).to eq("150.0000")
  end
end

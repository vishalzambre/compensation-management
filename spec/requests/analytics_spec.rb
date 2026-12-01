require "rails_helper"

RSpec.describe "Compensation analytics" do
  it "groups annualized pay by designation inside each currency" do
    user = create(:user, password: "password123")
    post "/api/v1/session", params: { email: user.email, password: "password123" }, as: :json
    create(:organization_setting)
    create(:currency, code: "INR", name: "Indian Rupee", minor_unit_exponent: 2)
    engineer = create(:designation, name: "Engineer")
    [ [ "USD", "100.0000" ], [ "USD", "200.0000" ], [ "INR", "1000.0000" ] ].each do |currency, amount|
      employee = create(:employee, designation: engineer)
      create(:compensation_record, employee: employee, created_by: user, currency: Currency.find(currency), amount: amount)
    end

    get "/api/v1/analytics/compensation", params: { group_by: "designation", as_of: "2026-12-01" }

    expect(response).to have_http_status(:ok)
    group = json["data"].sole
    expect(group).to include("key" => engineer.id, "label" => "Engineer", "employee_count" => 3)
    expect(group["by_currency"]).to eq([
      { "currency" => "INR", "employee_count" => 1, "total_annual" => "1000.0000", "average_annual" => "1000.0000", "median_annual" => "1000.0000" },
      { "currency" => "USD", "employee_count" => 2, "total_annual" => "300.0000", "average_annual" => "150.0000", "median_annual" => "150.0000" }
    ])
  end

  it "rejects an unknown grouping" do
    user = create(:user, password: "password123")
    post "/api/v1/session", params: { email: user.email, password: "password123" }, as: :json

    get "/api/v1/analytics/compensation", params: { group_by: "salary" }

    expect(response).to have_http_status(:unprocessable_content)
  end
end

require "rails_helper"

RSpec.describe "Compensations" do
  it "revises pay and rejects a correction that tries to move the effective date" do
    actor = create(:user, password: "password123")
    post "/api/v1/session", params: { email: actor.email, password: "password123" }, as: :json
    employee = create(:employee)
    current = create(:compensation_record, employee: employee, created_by: actor, amount: "8000.0000", pay_frequency: "monthly", effective_on: "2025-04-01")

    post "/api/v1/employees/#{employee.id}/compensations", params: {
      amount: "8500.0000", currency: "USD", pay_frequency: "monthly", effective_on: "2026-04-01"
    }, as: :json

    expect(response).to have_http_status(:created)
    expect(json.dig("data", "record", "annual_amount")).to eq("102000.0000")
    expect(json.dig("data", "superseded")).to include("id" => current.id, "superseded_on" => "2026-04-01")

    post "/api/v1/employees/#{employee.id}/compensations/#{json.dig("data", "record", "id")}/corrections", params: {
      amount: "9000.0000", currency: "USD", pay_frequency: "monthly", effective_on: "2027-01-01"
    }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(CompensationRecord.find(json_record_id(employee)).effective_on).to eq(Date.new(2026, 4, 1))
  end

  def json_record_id(employee)
    employee.compensation_records.order(effective_on: :desc).first.id
  end
end

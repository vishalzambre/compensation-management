require "rails_helper"

RSpec.describe "Audit logs" do
  it "lists one employee's changes, newest first, with the HR manager who made them" do
    user = create(:user, name: "Hana HR", password: "password123")
    post "/api/v1/session", params: { email: user.email, password: "password123" }, as: :json
    create(:currency)
    employee = create(:employee)
    other = create(:employee)
    employee.revise_compensation!({ amount: "1000.0000", currency_code: "USD", pay_frequency: "monthly", effective_on: Date.new(2024, 1, 1) }, actor: user)
    employee.update_identity!({ status: "on_leave" }, actor: user)
    other.update_identity!({ status: "terminated" }, actor: user)

    get "/api/v1/audit_logs", params: { employee_id: employee.id }

    expect(response).to have_http_status(:ok)
    expect(json["data"].map { |log| log["action"] }).to eq(%w[employee.updated compensation.revised])
    expect(json.dig("data", 0, "actor")).to eq("id" => user.id, "name" => "Hana HR")
    expect(json.dig("data", 0, "changeset")).to eq("status" => %w[active on_leave])
    expect(json.dig("data", 1, "changeset", "annual_amount")).to eq([ nil, "12000.0000" ])
    expect(json["meta"]).to include("total_count" => 2)
  end
end

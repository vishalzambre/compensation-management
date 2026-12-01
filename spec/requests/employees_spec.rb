require "rails_helper"

RSpec.describe "Employees" do
  def sign_in_hr(role: "hr_manager")
    user = create(:user, role: role, password: "password123")
    post "/api/v1/session", params: { email: user.email, password: "password123" }, as: :json
    user
  end

  it "requires a signed-in HR manager" do
    get "/api/v1/employees", as: :json
    expect(response).to have_http_status(:unauthorized)

    sign_in_hr(role: "auditor")
    get "/api/v1/employees", as: :json
    expect(response).to have_http_status(:forbidden)
  end

  it "paginates, searches, and refuses a mixed-currency salary sort" do
    sign_in_hr
    department = create(:department, name: "Engineering")
    create(:employee, first_name: "Ada", last_name: "Lovelace", email: "lovelace@acme.test", department: department, employee_code: "ACME-1")
    create(:employee, first_name: "Grace", last_name: "Hopper", email: "hopper@acme.test", department: department, employee_code: "ACME-2")
    create(:employee, first_name: "Alan", last_name: "Turing", email: "turing@acme.test", department: department, employee_code: "ACME-3")

    get "/api/v1/employees", params: { q: "lovelace", per_page: 1, page: 1 }, as: :json

    expect(response).to have_http_status(:ok)
    expect(json["data"].map { |row| row["employee_code"] }).to eq([ "ACME-1" ])
    expect(json["meta"]).to include("page" => 1, "per_page" => 1, "total_count" => 1, "total_pages" => 1)

    get "/api/v1/employees", params: { per_page: 500, page: 0 }, as: :json

    expect(json["meta"]).to include("page" => 1, "per_page" => 100, "total_count" => 3, "total_pages" => 1)
    expect(json["data"].size).to eq(3)

    get "/api/v1/employees", params: { sort: "annual_amount" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "code")).to eq("currency_required")
  end

  it "sorts annualized pay inside one currency" do
    actor = sign_in_hr
    low = create(:employee, last_name: "Low")
    high = create(:employee, last_name: "High")
    create(:compensation_record, employee: low, created_by: actor, amount: "50000.0000", pay_frequency: "annual", currency_code: "USD")
    create(:compensation_record, employee: high, created_by: actor, amount: "4000.0000", pay_frequency: "monthly", currency_code: "USD")

    get "/api/v1/employees", params: { sort: "annual_amount", currency: "USD" }, as: :json

    expect(json["data"].map { |row| row.dig("current_compensation", "annual_amount") }).to eq([ "48000.0000", "50000.0000" ])
    expect(json["data"].first["current_compensation"]).to include("amount" => "4000.0000", "pay_frequency" => "monthly")
  end

  it "creates an employee with a first compensation record and rejects unknown fields" do
    sign_in_hr
    department = create(:department)
    designation = create(:designation)
    country = create(:country)

    post "/api/v1/employees", params: {
      employee_code: "ACME-9",
      first_name: "Ada",
      last_name: "Lovelace",
      email: "ada@acme.test",
      department_id: department.id,
      designation_id: designation.id,
      country_code: country.code,
      joined_on: "2022-04-01",
      status: "active",
      compensation: { amount: "10000.0000", currency: "USD", pay_frequency: "monthly", effective_on: "2024-01-01" },
      bonus: "nope"
    }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(Employee.find_by(employee_code: "ACME-9")).to be_nil

    post "/api/v1/employees", params: {
      employee_code: "ACME-9",
      first_name: "Ada",
      last_name: "Lovelace",
      email: "ada@acme.test",
      department_id: department.id,
      designation_id: designation.id,
      country_code: country.code,
      joined_on: "2022-04-01",
      status: "active",
      compensation: { amount: "10000.0000", currency: "USD", pay_frequency: "monthly", effective_on: "2024-01-01" }
    }, as: :json

    expect(response).to have_http_status(:created)
    expect(json.dig("data", "current_compensation", "annual_amount")).to eq("120000.0000")
  end

  it "does not change the employee code" do
    sign_in_hr
    employee = create(:employee, employee_code: "ACME-1")

    patch "/api/v1/employees/#{employee.id}", params: { employee_code: "ACME-2", first_name: "Grace" }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(employee.reload.employee_code).to eq("ACME-1")
  end
end

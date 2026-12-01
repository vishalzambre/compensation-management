require "rails_helper"

RSpec.describe "Employee CSV" do
  it "imports valid rows, reports the invalid currency, and exports without a total line" do
    user = create(:user, password: "password123")
    post "/api/v1/session", params: { email: user.email, password: "password123" }, as: :json
    create(:department, name: "Engineering")
    create(:designation, name: "Engineer")
    create(:country)
    create(:currency)

    file = Tempfile.new([ "employees", ".csv" ])
    file.write(<<~CSV)
      employee_code,first_name,last_name,email,department,designation,country_code,joined_on,status,amount,currency,pay_frequency,weekly_hours,weeks_per_year,effective_on
      ACME-100,Grace,Hopper,grace@acme.test,Engineering,Engineer,US,2020-01-01,active,10000,USD,monthly,,,2024-01-01
      ACME-101,Bad,Row,bad@acme.test,Engineering,Engineer,US,2020-01-01,active,10000,ZZZ,monthly,,,2024-01-01
    CSV
    file.rewind

    post "/api/v1/imports/employees", params: { file: Rack::Test::UploadedFile.new(file.path, "text/csv") }

    expect(response).to have_http_status(:ok)
    expect(json["data"]).to include("created" => 1, "failed" => 1)
    expect(json.dig("data", "errors", 0, "row")).to eq(2)
    expect(json.dig("data", "errors", 0, "messages")).to include("currency is not a known ISO code")
    expect(Employee.find_by(employee_code: "ACME-100").compensation_records.first.annual_amount).to eq(BigDecimal("120000.0000"))

    get "/api/v1/exports/employees.csv"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("120000.0000")
    expect(response.body).not_to include("total")
    expect(CSV.parse(response.body, headers: true).headers).not_to include("total")
  end

  it "exports a name that looks like a formula as text" do
    user = create(:user, password: "password123")
    post "/api/v1/session", params: { email: user.email, password: "password123" }, as: :json
    create(:employee, first_name: "=HYPERLINK(\"http://evil.test\")", last_name: "-Smith")

    get "/api/v1/exports/employees.csv"

    row = CSV.parse(response.body, headers: true).first
    expect(row["first_name"]).to eq("'=HYPERLINK(\"http://evil.test\")")
    expect(row["last_name"]).to eq("'-Smith")
  end

  it "refuses a file larger than the import limit before reading it" do
    user = create(:user, password: "password123")
    post "/api/v1/session", params: { email: user.email, password: "password123" }, as: :json
    stub_const("Api::V1::ImportsController::MAX_FILE_SIZE", 10)
    file = Tempfile.new([ "employees", ".csv" ])
    file.write("employee_code,first_name\nACME-1,Ada\n")
    file.rewind

    post "/api/v1/imports/employees", params: { file: Rack::Test::UploadedFile.new(file.path, "text/csv") }

    expect(response).to have_http_status(:unprocessable_content)
    expect(json.dig("error", "message")).to include("larger than 5 MB")
    expect(Employee.count).to eq(0)
  end
end

require "rails_helper"

RSpec.describe "Sessions" do
  it "signs an HR manager in and out" do
    user = create(:user, email: "hr@acme.test", password: "password123")

    post "/api/v1/session", params: { email: "hr@acme.test", password: "password123" }, as: :json

    expect(response).to have_http_status(:ok)
    expect(json.dig("data", "email")).to eq("hr@acme.test")
    expect(json["data"]).not_to have_key("password")

    get "/api/v1/session", as: :json
    expect(response).to have_http_status(:ok)
    expect(json.dig("data", "id")).to eq(user.id)

    delete "/api/v1/session", as: :json
    expect(response).to have_http_status(:no_content)

    get "/api/v1/session", as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it "does not reveal whether the email exists" do
    create(:user, email: "hr@acme.test", password: "password123")

    post "/api/v1/session", params: { email: "hr@acme.test", password: "wrong" }, as: :json
    wrong_password = json

    post "/api/v1/session", params: { email: "missing@acme.test", password: "wrong" }, as: :json

    expect(response).to have_http_status(:unauthorized)
    expect(json).to eq(wrong_password)
    expect(json.dig("error", "message")).to eq("Invalid email or password.")
  end
end

require "rails_helper"

RSpec.describe "Health" do
  it "responds that the application is up" do
    get "/up"

    expect(response).to have_http_status(:ok)
  end
end

require "rails_helper"
require "cancan/matchers"

RSpec.describe Ability do
  it "lets an HR manager manage employees" do
    expect(Ability.new(build(:user))).to be_able_to(:manage, Employee)
  end

  it "denies a signed-out visitor" do
    expect(Ability.new(nil)).not_to be_able_to(:read, Employee)
  end

  it "denies a user who is not an HR manager" do
    expect(Ability.new(build(:user, role: "auditor"))).not_to be_able_to(:read, Employee)
  end
end

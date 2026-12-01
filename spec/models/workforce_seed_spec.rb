require "rails_helper"

RSpec.describe WorkforceSeed do
  it "loads a mixed multi-currency workforce without duplicating a second run" do
    actor = create(:user)

    described_class.call(count: 40, actor: actor)

    expect(Employee.count).to eq(40)
    expect(CompensationRecord.distinct.pluck(:currency_code).size).to be > 1
    expect(CompensationRecord.distinct.pluck(:pay_frequency)).to contain_exactly("annual", "hourly", "monthly")
    expect(CompensationRecord.where(currency_code: "JPY")).to exist
    expect(Employee.where.missing(:compensation_records).count).to be >= 1
    expect(Employee.joins(:compensation_records).group("employees.id").having("COUNT(compensation_records.id) > 1").count).not_to be_empty
    expect(ExchangeRate.find_by!(base_currency: "USD", quote_currency: "USD").rate).to eq(1)

    described_class.call(count: 40, actor: actor)

    expect(Employee.count).to eq(40)
  end
end

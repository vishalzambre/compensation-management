require "rails_helper"

RSpec.describe CompensationRecord do
  def money(record)
    format("%.4f", record.reload.annual_amount)
  end

  it "keeps an annual amount as entered" do
    record = create(:compensation_record, amount: "180000.0000", pay_frequency: "annual")

    expect(money(record)).to eq("180000.0000")
  end

  it "annualizes a monthly amount by twelve" do
    record = create(
      :compensation_record,
      amount: "100000.5000",
      pay_frequency: "monthly",
      currency: create(:currency, code: "INR", name: "Indian Rupee", minor_unit_exponent: 2)
    )

    expect(money(record)).to eq("1200006.0000")
  end

  it "annualizes an hourly rate from the hours stored on the record" do
    record = create(
      :compensation_record,
      amount: "25.5000",
      pay_frequency: "hourly",
      weekly_hours: "40.00",
      weeks_per_year: "52.00"
    )

    expect(money(record)).to eq("53040.0000")
  end

  it "annualizes part-time hourly pay without treating salaried pay as hourly" do
    record = create(
      :compensation_record,
      amount: "30.0000",
      pay_frequency: "hourly",
      weekly_hours: "20.00",
      weeks_per_year: "52.00",
      currency: create(:currency, code: "EUR", name: "Euro", minor_unit_exponent: 2)
    )

    expect(money(record)).to eq("31200.0000")
  end

  it "rejects hourly pay that omits weekly hours" do
    record = build(:compensation_record, pay_frequency: "hourly", weekly_hours: nil, weeks_per_year: "52.00")

    expect(record).not_to be_valid
    expect(record.errors[:weekly_hours]).to include("is required when pay frequency is hourly")
  end

  it "rejects hours on a monthly salary" do
    record = build(:compensation_record, pay_frequency: "monthly", weekly_hours: "40.00", weeks_per_year: "52.00")

    expect(record).not_to be_valid
    expect(record.errors[:weekly_hours]).to include("must be blank unless pay frequency is hourly")
  end

  it "uses the organization default weeks per year when an hourly record omits them" do
    create(:organization_setting)
    record = create(
      :compensation_record,
      amount: "25.5000",
      pay_frequency: "hourly",
      weekly_hours: "40.00",
      weeks_per_year: nil
    )

    expect(record.weeks_per_year).to eq(BigDecimal("52.0"))
    expect(money(record)).to eq("53040.0000")
  end
end

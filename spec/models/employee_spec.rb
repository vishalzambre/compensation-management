require "rails_helper"

RSpec.describe Employee do
  let(:actor) { create(:user) }

  def pay(employee, **attributes)
    create(:compensation_record, { employee: employee, created_by: actor }.merge(attributes))
  end

  it "closes the previous window when a later revision is added" do
    employee = create(:employee)
    current = pay(employee, amount: "8000.0000", pay_frequency: "monthly", effective_on: Date.new(2025, 4, 1))

    result = employee.revise_compensation!(
      { amount: "8500.0000", currency_code: "USD", pay_frequency: "monthly", effective_on: Date.new(2026, 4, 1), created_by: actor },
      actor: actor
    )

    expect(current.reload.superseded_on).to eq(Date.new(2026, 4, 1))
    expect(result[:record].annual_amount).to eq(BigDecimal("102000.0000"))
    expect(employee.compensation_records.in_force_on(Date.new(2026, 3, 1))).to contain_exactly(current)
    expect(employee.compensation_records.in_force_on(Date.new(2026, 4, 1))).to contain_exactly(result[:record])
  end

  it "does not treat a future open revision as the pay in force today" do
    employee = create(:employee)
    current = pay(employee, effective_on: Date.new(2024, 1, 1), amount: "180000.0000")

    future = employee.revise_compensation!(
      { amount: "200000.0000", currency_code: "USD", pay_frequency: "annual", effective_on: Date.new(2027, 1, 1) },
      actor: actor
    ).fetch(:record)

    expect(future.superseded_on).to be_nil
    expect(employee.compensation_records.in_force_on(Date.new(2026, 12, 1))).to contain_exactly(current)
  end

  it "rejects a revision that is not after the latest effective date" do
    employee = create(:employee)
    pay(employee, effective_on: Date.new(2025, 1, 1))

    expect {
      employee.revise_compensation!(
        { amount: "100.0000", currency_code: "USD", pay_frequency: "annual", effective_on: Date.new(2025, 1, 1) },
        actor: actor
      )
    }.to raise_error(ActiveRecord::RecordInvalid, /after 2025-01-01/)
  end

  it "corrects the rate without moving the effective window" do
    employee = create(:employee)
    record = pay(employee, amount: "10000.0000", pay_frequency: "monthly", effective_on: Date.new(2024, 1, 1))

    corrected = employee.correct_compensation!(
      record,
      { amount: "11000.0000", currency_code: "USD", pay_frequency: "monthly", weekly_hours: nil, weeks_per_year: nil },
      actor: actor
    )

    expect(corrected.effective_on).to eq(Date.new(2024, 1, 1))
    expect(corrected.superseded_on).to be_nil
    expect(format("%.4f", corrected.annual_amount)).to eq("132000.0000")
    expect(AuditLog.last.action).to eq("compensation.corrected")
    expect(AuditLog.last.changeset["annual_amount"]).to eq([ "120000.0000", "132000.0000" ])
  end

  it "rejects overlapping windows in the database" do
    employee = create(:employee)
    pay(employee, effective_on: Date.new(2024, 1, 1), superseded_on: Date.new(2025, 1, 1))

    expect {
      CompensationRecord.insert_all!([ {
        employee_id: employee.id,
        amount: "1.0000",
        currency_code: "USD",
        pay_frequency: "annual",
        effective_on: Date.new(2024, 6, 1),
        created_by_id: actor.id,
        created_at: Time.current
      } ])
    }.to raise_error(ActiveRecord::StatementInvalid)
  end

  it "refuses to change the employee code" do
    employee = create(:employee, employee_code: "ACME-1")

    employee.employee_code = "ACME-2"

    expect(employee).not_to be_valid
    expect(employee.errors[:employee_code]).to include("cannot be changed")
  end
end

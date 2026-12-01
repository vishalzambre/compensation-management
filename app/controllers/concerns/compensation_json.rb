module CompensationJson
  extend ActiveSupport::Concern
  include MoneyStrings

  private

  def employee_json(employee, compensation, compensation_count: nil)
    payload = {
      id: employee.id,
      employee_code: employee.employee_code,
      first_name: employee.first_name,
      last_name: employee.last_name,
      email: employee.email,
      department: { id: employee.department_id, name: employee.department.name },
      designation: { id: employee.designation_id, name: employee.designation.name },
      country: { code: employee.country_code, name: employee.country.name },
      joined_on: employee.joined_on.iso8601,
      status: employee.status,
      current_compensation: compensation && compensation_json(compensation)
    }
    payload[:compensation_count] = compensation_count unless compensation_count.nil?
    payload
  end

  def compensation_json(record)
    {
      id: record.id,
      amount: money_string(record.amount),
      currency: record.currency_code,
      pay_frequency: record.pay_frequency,
      weekly_hours: record.weekly_hours&.to_s("F"),
      weeks_per_year: record.weeks_per_year&.to_s("F"),
      annual_amount: money_string(record.annual_amount),
      effective_on: record.effective_on.iso8601,
      superseded_on: record.superseded_on&.iso8601
    }
  end

  def compensation_attributes(payload)
    {
      amount: payload["amount"],
      currency_code: payload["currency"],
      pay_frequency: payload["pay_frequency"],
      weekly_hours: blank_to_nil(payload["weekly_hours"]),
      weeks_per_year: blank_to_nil(payload["weeks_per_year"]),
      effective_on: payload["effective_on"]
    }
  end

  def blank_to_nil(value)
    value.presence
  end

  def preload_employees(records)
    ActiveRecord::Associations::Preloader.new(
      records: records,
      associations: %i[department designation country]
    ).call
  end
end

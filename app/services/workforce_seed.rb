# Builds a deterministic workforce for local development and the assessment seed.
#
# Reference data and exchange rates are inserted with find-or-create. Employees
# are inserted only when the table is empty, in batches, so running the seed
# again does not duplicate people. Annualized pay is left to the database.
class WorkforceSeed
  CURRENCIES = [
    [ "USD", "US Dollar", 2 ],
    [ "INR", "Indian Rupee", 2 ],
    [ "EUR", "Euro", 2 ],
    [ "GBP", "British Pound", 2 ],
    [ "SGD", "Singapore Dollar", 2 ],
    [ "AED", "UAE Dirham", 2 ],
    [ "JPY", "Japanese Yen", 0 ],
    [ "BRL", "Brazilian Real", 2 ],
    [ "CAD", "Canadian Dollar", 2 ],
    [ "AUD", "Australian Dollar", 2 ]
  ].freeze

  COUNTRIES = [
    [ "US", "United States", "USD" ],
    [ "IN", "India", "INR" ],
    [ "DE", "Germany", "EUR" ],
    [ "GB", "United Kingdom", "GBP" ],
    [ "SG", "Singapore", "SGD" ],
    [ "AE", "United Arab Emirates", "AED" ],
    [ "JP", "Japan", "JPY" ],
    [ "BR", "Brazil", "BRL" ],
    [ "CA", "Canada", "CAD" ],
    [ "AU", "Australia", "AUD" ]
  ].freeze

  RATES = {
    "USD" => "1",
    "INR" => "0.012",
    "EUR" => "1.08",
    "GBP" => "1.27",
    "SGD" => "0.74",
    "AED" => "0.2723",
    "JPY" => "0.0067",
    "BRL" => "0.18",
    "CAD" => "0.73",
    "AUD" => "0.65"
  }.freeze

  DEPARTMENTS = [ "Engineering", "Product", "People", "Sales", "Finance", "Operations" ].freeze
  DESIGNATIONS = [ "Associate", "Engineer", "Senior Engineer", "Manager", "Director" ].freeze
  FIRST_NAMES = %w[Ada Grace Alan Barbara Katherine Margaret Anita Radia Mary Linus].freeze
  LAST_NAMES = %w[Lovelace Hopper Turing Liskov Johnson Hamilton Johnson Perlman Keller Torvalds].freeze
  SEED = 20_261_201

  def self.call(count:, actor:)
    new(count:, actor:).call
  end

  def initialize(count:, actor:)
    @count = count
    @actor = actor
  end

  def call
    load_reference_data
    insert_people if Employee.none?
    @count
  end

  private

  def load_reference_data
    CURRENCIES.each do |code, name, exponent|
      Currency.find_or_create_by!(code: code) { |currency| currency.assign_attributes(name: name, minor_unit_exponent: exponent) }
    end
    COUNTRIES.each do |code, name, currency|
      Country.find_or_create_by!(code: code) { |country| country.assign_attributes(name: name, default_currency_code: currency) }
    end
    @departments = DEPARTMENTS.map { |name| Department.find_or_create_by!(name: name) }
    @designations = DESIGNATIONS.map { |name| Designation.find_or_create_by!(name: name) }
    OrganizationSetting.find_or_create_by!(id: 1) do |setting|
      setting.reporting_currency = "USD"
      setting.default_weeks_per_year = "52.00"
      setting.default_weekly_hours = "40.00"
    end
    RATES.each do |quote, rate|
      ExchangeRate.find_or_create_by!(base_currency: "USD", quote_currency: quote, as_of: Date.new(2026, 1, 1)) do |row|
        row.rate = rate
        row.source = "seed"
        row.created_by = @actor
      end
    end
  end

  # Inserts the employees and their pay rows in batches.
  #
  # Country, department, designation, and first name come from a fixed-seed
  # Random, not from <tt>index % size</tt>. The list sizes share factors
  # (10 countries, 6 departments, 5 designations), so modulo picks would tie
  # them together: every person in a country would share one designation and
  # pay frequency, and some country and department pairs would never occur.
  # The fixed seed keeps every run identical.
  def insert_people
    now = Time.current
    missing_count = @count >= 10 ? [ @count / 200, 1 ].max : 0
    random = Random.new(SEED)
    employees = Array.new(@count) do |index|
      country = COUNTRIES.sample(random: random)
      {
        employee_code: format("ACME-%06d", index + 1),
        first_name: FIRST_NAMES.sample(random: random),
        last_name: LAST_NAMES[(index / FIRST_NAMES.size) % LAST_NAMES.size],
        email: "employee#{index + 1}@acme.test",
        department_id: @departments.sample(random: random).id,
        designation_id: @designations.sample(random: random).id,
        country_code: country[0],
        joined_on: Date.new(2016, 1, 1) + (index % 3000),
        status: status_for(index),
        created_at: now,
        updated_at: now
      }
    end

    employees.each_slice(1000) { |batch| Employee.insert_all!(batch) }
    inserted = Employee.order(:employee_code).pluck(:id, :employee_code, :joined_on, :country_code)
    compensations = []
    inserted.each_with_index do |(id, _code, joined_on, country_code), index|
      next if index >= @count - missing_count

      compensations.concat(compensation_rows(id, index, joined_on, country_code, now))
    end
    compensations.each_slice(1000) { |batch| CompensationRecord.insert_all!(batch) }
  end

  def compensation_rows(employee_id, index, joined_on, country_code, now)
    currency = index % 20 == 0 ? "USD" : COUNTRIES.find { |code, _, _| code == country_code }[2]
    frequency = frequency_for(index)
    amount = local_amount(amount_for(index, frequency), currency)
    factors = factors_for(index, frequency)
    if index % 10 == 0
      raised_on = joined_on + 365
      [
        row(employee_id, amount, currency, frequency, factors, joined_on, raised_on, now),
        row(employee_id, (BigDecimal(amount) * BigDecimal("1.08")).round(4).to_s("F"), currency, frequency, factors, raised_on, nil, now)
      ]
    else
      [ row(employee_id, amount, currency, frequency, factors, joined_on, nil, now) ]
    end
  end

  def row(employee_id, amount, currency, frequency, factors, effective_on, superseded_on, now)
    {
      employee_id: employee_id,
      amount: amount,
      currency_code: currency,
      pay_frequency: frequency,
      weekly_hours: factors[:weekly_hours],
      weeks_per_year: factors[:weeks_per_year],
      effective_on: effective_on,
      superseded_on: superseded_on,
      created_by_id: @actor.id,
      created_at: now
    }
  end

  def status_for(index)
    return "terminated" if index % 80 == 0 && index.positive?
    return "on_leave" if index % 50 == 0 && index.positive?

    "active"
  end

  def frequency_for(index)
    case index % 10
    when 0, 1 then "hourly"
    when 2, 3, 4, 5 then "monthly"
    else "annual"
    end
  end

  def amount_for(index, frequency)
    case frequency
    when "hourly" then (15 + (index % 30)).to_s
    when "monthly" then (3000 + (index % 40) * 250).to_s
    else (50000 + (index % 80) * 1500).to_s
    end
  end

  # Converts a USD-scale seed amount into the pay currency.
  #
  # amount_for produces figures that are plausible in US dollars. Without this
  # step an Indian salary of 54,000 INR a year, about 650 USD, would sit beside
  # a US salary of 54,000 USD. Dividing by the seeded rate (USD per one unit of
  # the currency) keeps every currency on the same real-world scale, so the
  # reporting-currency rollup compares like with like.
  #
  # ==== Parameters
  # * +usd_amount+ - decimal String from amount_for
  # * +currency+ - ISO code with an entry in RATES
  #
  # ==== Returns
  # A decimal String in the pay currency, rounded to whole units for salaried
  # pay and to two places for hourly rates below 100 units.
  def local_amount(usd_amount, currency)
    local = BigDecimal(usd_amount) / BigDecimal(RATES.fetch(currency))
    local.round(local < 100 ? 2 : 0, BigDecimal::ROUND_HALF_UP).to_d.to_s("F")
  end

  def factors_for(index, frequency)
    return { weekly_hours: nil, weeks_per_year: nil } unless frequency == "hourly"

    { weekly_hours: index % 15 == 0 ? "20.00" : "40.00", weeks_per_year: "52.00" }
  end
end

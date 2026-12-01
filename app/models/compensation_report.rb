# Aggregates annualized base pay for a population on an as-of date.
#
# Totals, averages, and medians are grouped by currency. The reporting-currency
# figure converts each person with the latest stored rate on or before the
# as-of date, rounds half away from zero to 4 decimal places, then sums.
# A person with no rate stays in the native totals and is counted as excluded.
class CompensationReport
  include MoneyStrings

  POPULATIONS = {
    "employed" => %w[active on_leave],
    "active" => %w[active],
    "on_leave" => %w[on_leave],
    "terminated" => %w[terminated],
    "all" => %w[active on_leave terminated]
  }.freeze

  METHODOLOGY = "Per employed employee with a compensation window covering as_of: convert annualized base pay using the latest exchange rate whose as_of is on or before the dashboard as_of, round half away from zero to 4 decimal places, then sum. Employees with no rate are excluded from this object and remain in native_totals."

  GROUP_COLUMNS = {
    "country" => [ "e.country_code", "countries.name", "countries" ],
    "department" => [ "e.department_id", "departments.name", "departments" ],
    "designation" => [ "e.designation_id", "designations.name", "designations" ]
  }.freeze

  def self.call(as_of:, population: "employed")
    new(as_of:, population:).call
  end

  def initialize(as_of:, population: "employed")
    @as_of = as_of
    @population = population
    @statuses = POPULATIONS.fetch(population)
    @reporting_currency = OrganizationSetting.current.reporting_currency
  end

  def call
    {
      as_of: @as_of.iso8601,
      population: @population,
      headcount: headcount,
      missing_compensation_count: missing_compensation_count,
      native_totals: native_totals,
      reporting_total: reporting_total,
      by_country: groups(group_by: "country"),
      by_department: groups(group_by: "department")
    }
  end

  # @param group_by [String] "country", "department", or "designation"
  # @param currency [String, nil] when set, only people paid in that currency are included
  # @return [Array<Hash>]
  def groups(group_by:, currency: nil)
    key_sql, label_sql, join_sql = GROUP_COLUMNS.fetch(group_by)
    rows = select_all(<<~SQL)
      SELECT #{key_sql} AS group_key,
             #{label_sql} AS group_label,
             c.currency_code,
             COUNT(*) FILTER (WHERE c.id IS NOT NULL) AS paid_count,
             COUNT(*) FILTER (WHERE c.id IS NULL) AS missing_count,
             SUM(c.annual_amount) AS total_annual,
             ROUND(AVG(c.annual_amount), 4) AS average_annual,
             ROUND((percentile_cont(0.5) WITHIN GROUP (ORDER BY c.annual_amount))::numeric, 4) AS median_annual
      FROM employees e
      #{compensation_join(currency)}
      LEFT JOIN #{join_sql} ON #{join_sql}.#{join_sql == "countries" ? "code" : "id"} = #{key_sql}
      WHERE e.status IN (#{status_list})
      GROUP BY #{key_sql}, #{label_sql}, c.currency_code
      ORDER BY #{label_sql}, c.currency_code
    SQL

    rows.group_by { |row| row["group_key"] }.map do |_key, group_rows|
      paid = group_rows.select { |row| row["currency_code"].present? }
      {
        key: cast_key(group_by, group_rows.first["group_key"]),
        label: group_rows.first["group_label"],
        employee_count: group_rows.sum { |row| row["paid_count"].to_i + row["missing_count"].to_i },
        missing_compensation_count: group_rows.sum { |row| row["missing_count"].to_i },
        by_currency: paid.map { |row| currency_block(row) }
      }
    end
  end

  private

  def headcount
    rows = select_all("SELECT e.status, COUNT(*) AS count FROM employees e GROUP BY e.status")
    counts = rows.to_h { |row| [ row["status"], row["count"].to_i ] }
    Employee::STATUSES.index_with { |status| counts[status] || 0 }
  end

  def missing_compensation_count
    select_value(<<~SQL)
      SELECT COUNT(*)
      FROM employees e
      #{compensation_join}
      WHERE e.status IN (#{status_list}) AND c.id IS NULL
    SQL
  end

  def native_totals
    select_all(<<~SQL).map { |row| currency_block(row) }
      SELECT c.currency_code,
             COUNT(*) AS paid_count,
             SUM(c.annual_amount) AS total_annual,
             ROUND(AVG(c.annual_amount), 4) AS average_annual,
             ROUND((percentile_cont(0.5) WITHIN GROUP (ORDER BY c.annual_amount))::numeric, 4) AS median_annual
      FROM employees e
      #{compensation_join}
      WHERE e.status IN (#{status_list}) AND c.id IS NOT NULL
      GROUP BY c.currency_code
      ORDER BY c.currency_code
    SQL
  end

  def reporting_total
    row = select_all(<<~SQL).first
      SELECT COUNT(*) FILTER (WHERE c.id IS NOT NULL AND rates.rate IS NOT NULL) AS included_count,
             COUNT(*) FILTER (WHERE c.id IS NOT NULL AND rates.rate IS NULL) AS excluded_count,
             COALESCE(SUM(ROUND(c.annual_amount * rates.rate, 4)) FILTER (WHERE rates.rate IS NOT NULL), 0) AS total_annual,
             ROUND(AVG(ROUND(c.annual_amount * rates.rate, 4)) FILTER (WHERE rates.rate IS NOT NULL), 4) AS average_annual,
             MAX(rates.as_of) AS rate_as_of
      FROM employees e
      #{compensation_join}
      LEFT JOIN LATERAL (
        SELECT rate, as_of
        FROM exchange_rates
        WHERE base_currency = #{quote(@reporting_currency)}
          AND quote_currency = c.currency_code
          AND as_of <= #{quote(@as_of)}
        ORDER BY as_of DESC
        LIMIT 1
      ) rates ON TRUE
      WHERE e.status IN (#{status_list})
    SQL
    included = row["included_count"].to_i
    {
      currency: @reporting_currency,
      total_annual: money_string(row["total_annual"] || 0),
      average_annual: included.zero? ? nil : money_string(row["average_annual"]),
      included_count: included,
      excluded_count: row["excluded_count"].to_i,
      rate_as_of: (row["rate_as_of"] || @as_of).to_date.iso8601,
      methodology: METHODOLOGY
    }
  end

  def currency_block(row)
    {
      currency: row["currency_code"],
      employee_count: row["paid_count"].to_i,
      total_annual: money_string(row["total_annual"]),
      average_annual: money_string(row["average_annual"]),
      median_annual: money_string(row["median_annual"])
    }
  end

  def compensation_join(currency = nil)
    join = currency.present? ? "INNER JOIN" : "LEFT JOIN"
    currency_clause = currency.present? ? "AND c.currency_code = #{quote(currency)}" : ""
    <<~SQL
      #{join} compensation_records c
        ON c.employee_id = e.id
       AND c.effective_on <= #{quote(@as_of)}
       AND (c.superseded_on IS NULL OR c.superseded_on > #{quote(@as_of)})
       #{currency_clause}
    SQL
  end

  def status_list
    @statuses.map { |status| quote(status) }.join(", ")
  end

  def cast_key(group_by, value)
    group_by == "country" ? value : value.to_i
  end

  def select_all(sql)
    ActiveRecord::Base.connection.select_all(sql).to_a
  end

  def select_value(sql)
    ActiveRecord::Base.connection.select_value(sql).to_i
  end

  def quote(value)
    ActiveRecord::Base.connection.quote(value)
  end
end

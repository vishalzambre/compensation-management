# Filters, sorts, and paginates employees.
#
# Salary sort is refused unless a single currency is selected, because mixed
# currencies are not one ordered scale. Reporting-currency sort is explicit
# and places people with no exchange rate last.
class EmployeeQuery
  class CurrencyRequired < StandardError; end

  DEFAULT_PER_PAGE = 25
  MAX_PER_PAGE = 100

  def initialize(params)
    @params = params
  end

  def as_of
    @as_of ||= @params[:as_of].present? ? Date.iso8601(@params[:as_of].to_s) : Date.current
  end

  def relation
    scope = filtered_scope
    apply_sort(scope)
  end

  def page_records
    total = filtered_scope.count
    records = relation.offset((page - 1) * per_page).limit(per_page).to_a
    [ records, meta(total) ]
  end

  def compensations_for(records)
    CompensationRecord.in_force_on(as_of).where(employee_id: records.map(&:id)).index_by(&:employee_id)
  end

  def reporting_sort?
    sort_key == "reporting_annual_amount"
  end

  private

  def filtered_scope
    scope = Employee.all
    if q.present?
      escaped = q.gsub(/[\\%_]/) { |character| "\\#{character}" }
      scope = scope.where(
        "lower(first_name || ' ' || last_name || ' ' || (email::text) || ' ' || employee_code) LIKE ? ESCAPE '\\'",
        "%#{escaped}%"
      )
    end
    scope = scope.where(country_code: @params[:country]) if @params[:country].present?
    scope = scope.where(department_id: @params[:department_id]) if @params[:department_id].present?
    scope = scope.where(designation_id: @params[:designation_id]) if @params[:designation_id].present?
    scope = scope.where(status: @params[:status]) if @params[:status].present?
    if @params[:currency].present?
      scope = scope.where(id: CompensationRecord.in_force_on(as_of).where(currency_code: @params[:currency]).select(:employee_id))
    end
    scope
  end

  def apply_sort(scope)
    direction = sort_descending? ? "DESC" : "ASC"
    case sort_key
    when "joined_on"
      scope.order(Arel.sql("employees.joined_on #{direction}"), :id)
    when "country"
      scope.order(Arel.sql("employees.country_code #{direction}"), :id)
    when "department"
      scope.joins(:department).order(Arel.sql("departments.name #{direction}"), :id)
    when "annual_amount"
      raise CurrencyRequired if @params[:currency].blank?

      scope.joins(in_force_join).order(Arel.sql("current_pay.annual_amount #{direction}"), :id)
    when "reporting_annual_amount"
      scope.joins(in_force_join(required: false)).joins(rate_join).order(
        Arel.sql("ROUND(current_pay.annual_amount * reporting_rates.rate, 4) #{direction} NULLS LAST, employees.id")
      )
    else
      scope.order(Arel.sql("employees.last_name #{direction}, employees.first_name #{direction}"), :id)
    end
  end

  def in_force_join(required: true)
    join = required ? "INNER JOIN" : "LEFT JOIN"
    ActiveRecord::Base.sanitize_sql_array([
      "#{join} compensation_records current_pay ON current_pay.employee_id = employees.id AND current_pay.effective_on <= ? AND (current_pay.superseded_on IS NULL OR current_pay.superseded_on > ?) #{currency_clause}",
      as_of,
      as_of
    ])
  end

  def currency_clause
    return "" if @params[:currency].blank?

    ActiveRecord::Base.sanitize_sql_array([ "AND current_pay.currency_code = ?", @params[:currency] ])
  end

  def rate_join
    reporting = OrganizationSetting.current.reporting_currency
    ActiveRecord::Base.sanitize_sql_array([ <<~SQL, reporting, as_of ])
      LEFT JOIN LATERAL (
        SELECT rate
        FROM exchange_rates
        WHERE base_currency = ?
          AND quote_currency = current_pay.currency_code
          AND as_of <= ?
        ORDER BY as_of DESC
        LIMIT 1
      ) reporting_rates ON TRUE
    SQL
  end

  def meta(total)
    payload = {
      page: page,
      per_page: per_page,
      total_count: total,
      total_pages: total.zero? ? 0 : (total.to_f / per_page).ceil
    }
    if reporting_sort?
      payload[:reporting_currency] = OrganizationSetting.current.reporting_currency
      payload[:rate_as_of] = as_of.iso8601
    end
    payload
  end

  def page
    value = @params.fetch(:page, 1).to_i
    value.positive? ? value : 1
  end

  def per_page
    value = @params.fetch(:per_page, DEFAULT_PER_PAGE).to_i
    return DEFAULT_PER_PAGE if value <= 0

    [ value, MAX_PER_PAGE ].min
  end

  def q
    @params[:q].to_s.strip.downcase
  end

  def sort_key
    @params[:sort].to_s.delete_prefix("-").presence || "name"
  end

  def sort_descending?
    @params[:sort].to_s.start_with?("-")
  end
end

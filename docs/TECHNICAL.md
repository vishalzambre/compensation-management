# Technical walkthrough

Read this before the interview. It follows one request from the browser to PostgreSQL, then the pay rules the code is built around. Design detail that this file does not repeat lives in [DATA_MODEL.md](DATA_MODEL.md) and [API.md](API.md). What is on screen is in [FEATURES.md](FEATURES.md).

## What this system is

An HR manager records base pay for about 10,000 people in several countries. Each pay change is a new row with a date window. Reports never add US dollars to rupees. They show one total per currency, and one labeled total in the reporting currency after a stored exchange rate is applied.

The UI is a React app. The API is Rails. The database is PostgreSQL. There is one role, `hr_manager`.

## How a request moves

```text
Browser  http://localhost:5173
  React page
    fetch /api/v1/...   (cookie is sent automatically)
      Vite dev server proxies /api to http://127.0.0.1:3000
        Rails router  config/routes.rb
          ApplicationController  session cookie, then CanCanCan
            Controller
              Model or service
                PostgreSQL
```

In production the React build and the API are meant to share one origin, so the session cookie is first-party. CORS is left disabled on purpose. `config/environments/production.rb` sets `force_ssl`, which marks the cookie Secure.

### Sign in

1. `frontend/src/pages/Login.tsx` posts `{ email, password }` to `POST /api/v1/session`.
2. `SessionsController#create` skips the normal "must be signed in" check, finds the user, and calls Devise `valid_password?`.
3. A wrong email and a wrong password return the same `401`. The message does not say which one failed.
4. Success calls Devise `sign_in`, which writes an HTTP-only `SameSite=Lax` cookie. The JSON body is `{ id, email, name, role }`. The password never comes back.
5. Later requests hit `ApplicationController#authenticate_user!`. No cookie means `401`.
6. `authorize_hr_manager!` loads `Ability`. Only `role == "hr_manager"` gets `can :manage, :all`. Any other signed-in role gets `403`.

`User` uses Devise `database_authenticatable`. The column is `encrypted_password`, a bcrypt digest.

### Employee list

1. `frontend/src/pages/Employees.tsx` calls `GET /api/v1/employees?page=&per_page=25&sort=&q=&status=&currency=`.
2. `EmployeesController#index` builds an `EmployeeQuery`.
3. `EmployeeQuery` filters in SQL, then `Paginates` (`app/services/paginates.rb`) asks Pagy for one page. Pagy runs a `COUNT` and a `LIMIT`/`OFFSET`. `per_page` above 100 is cut to 100.
4. The page of employees is preloaded with department, designation, and country (`CompensationJson#preload_employees`). Current pay for those ids is one more query: `compensations_for`.
5. The JSON `meta` is `page`, `per_page`, `total_count`, `total_pages`.

Sort by `annual_amount` without a `currency` parameter raises `EmployeeQuery::CurrencyRequired`. The controller renders `422` and `currency_required`. Mixed currencies are not one ordered list.

Search lowercases the typed text and uses `LIKE` on `lower(first_name || last_name || email || employee_code)`. The same expression has a GIN trigram index, `index_employees_search`, so the leading wildcard does not have to scan the whole table.

### Add a person

`/employees/new` validates in the browser, then `POST /api/v1/employees`. Unknown JSON keys are rejected. `Employee.create_with_optional_compensation!` inserts the person, writes `employee.created` to `audit_logs`, and, when pay was sent, calls `revise_compensation!`.

### Revise pay

`EmployeeDetail` posts to `POST /api/v1/employees/:id/compensations`. `Employee#revise_compensation!` does all of this in one transaction:

1. `lock!` the employee row so two raises cannot both stay open.
2. Load the latest compensation by `effective_on`.
3. Refuse the new date unless it is strictly after that latest date. History is not spliced.
4. Set the previous row's `superseded_on` to the new `effective_on`. The old window is `[old_start, new_start)`.
5. Insert the new row. PostgreSQL fills `annual_amount`. Ruby does not calculate it on the way in.
6. Reload, then write `compensation.revised`, including the generated annual amount and the previous window's new end date.

A correction (`POST .../corrections`) updates amount, currency, and frequency on an existing row and leaves `effective_on` and `superseded_on` alone. The audit action is `compensation.corrected`. The React app does not call this route. The API does.

There is no delete route for compensation or employees. `has_many :compensation_records, dependent: :restrict_with_exception` would also refuse to destroy a person who has pay history.

### Dashboard

`/report` calls `GET /api/v1/dashboard?as_of=`. `DashboardController` checks `employment_status` against a fixed list and calls `CompensationReport`.

`headcount` counts every employee by status. It ignores the population filter. Pay figures use the population. The default population is `employed`, which means `active` and `on_leave`.

Every pay query joins the compensation row whose window covers `as_of`:

```text
effective_on <= as_of AND (superseded_on IS NULL OR superseded_on > as_of)
```

A future raise does not change today's total. "Current" is not "the row with a null end date."

`native_totals` groups those rows by `currency_code` and returns count, sum, average, and median of `annual_amount`. `percentile_cont(0.5)` is the median.

`reporting_total` is a second query. For each person it lateral-joins the latest `exchange_rates` row with `base_currency` equal to the organization reporting currency, `quote_currency` equal to the person's currency, and `as_of` on or before the dashboard date. It multiplies, rounds to 4 decimal places per person, then sums. A person with no rate stays in `native_totals` and increments `excluded_count`.

`by_country` and `by_department` use the same join and do not collapse two currencies inside one country into one number.

## Money rules

Stored on `compensation_records.annual_amount`, generated by PostgreSQL:

| Pay frequency | Annualized base pay |
|---|---|
| annual | amount |
| monthly | round(amount × 12, 4) |
| hourly | round(amount × weekly_hours × weeks_per_year, 4) |

Hourly rows must store hours (greater than 0, at most 80) and weeks (1 through 52). Annual and monthly rows must leave both null. Those rules are a `CHECK` constraint, not only a Rails validation. Changing the organization default later does not rewrite old hourly rows.

`amount` and `annual_amount` are `numeric(19,4)`. JSON sends them as strings such as `"53040.0000"`. `MoneyStrings#money_string` formats with `BigDecimal`. The client formats display with `currencies.minor_unit_exponent` (`frontend/src/money.ts`). JPY can be exponent 0. Do not assume two decimal places.

A rate means "reporting units per 1 unit of the employee currency." USD to itself is rate `1`. Multiply, do not divide.

Worked figures used in the specs:

- `100000.5000` INR monthly becomes `1200006.0000` annualized, then `14400.0720` USD at rate `0.012`.
- `25.5000` USD hourly at 40 × 52 becomes `53040.0000`.
- `5000000` JPY annual becomes `33500.0000` USD at rate `0.0067`.
- Those three plus nothing else in the rollup: `227900.0720` USD. Drop the INR rate and the rollup is `213500.0000` with `excluded_count` 1.

## Tables that matter

| Table | What one row means |
|---|---|
| `employees` | A person. `employee_code` and `email` are unique. `employee_code` cannot change. Status is `active`, `on_leave`, or `terminated`. |
| `compensation_records` | One contracted rate for a date window. |
| `exchange_rates` | One rate for a currency pair on a date. Insert only. Unique on `(base_currency, quote_currency, as_of)`. |
| `organization_settings` | Exactly one row, forced by `CHECK (id = 1)`. Reporting currency and the default hourly factors for new rows. |
| `audit_logs` | Who changed what. `changeset` is JSON of `[before, after]` pairs. |
| `users` | HR logins. |
| `countries`, `currencies`, `departments`, `designations` | Reference data. Country does not decide pay currency. |

The overlap rule is a GiST exclusion constraint: two windows for the same employee cannot overlap. A partial unique index also allows only one row per employee with `superseded_on IS NULL`.

`exchange_rates` does not grow with headcount. The seed is 10 USD-base rows on 2026-01-01. A monthly update of those pairs is about 120 rows a year.

## Where the code lives

ActiveRecord, in `app/models`: `Employee`, `CompensationRecord`, `ExchangeRate`, `AuditLog`, `User`, `OrganizationSetting`, `Ability`, and the reference models.

Not ActiveRecord, in `app/services`:

| Class | Job |
|---|---|
| `EmployeeQuery` | Filter, sort, and paginate people. |
| `CompensationReport` | Dashboard and analytics SQL. |
| `EmployeeCsv` | Validate a CSV, then save valid rows. Export streams 500 employees at a time. |
| `WorkforceSeed` | Reference data, rates, the HR user, and 10,000 employees. |
| `Paginates` | Pagy offset pagination. Defaults are in `config/initializers/pagy.rb`. |

Controllers under `app/controllers/api/v1` are thin. They check keys, call a model or service, and render JSON.

## Scale, in the shape the code already has

10,000 employees and a few pay rows each is a small PostgreSQL database. The expensive paths stay in SQL:

- The list never loads all employees. It loads one page, three associations, and one pay query.
- The dashboard never sums in Ruby. It uses `GROUP BY`, `FILTER`, and a lateral rate lookup.
- Export walks `in_batches` of 500 and writes CSV as an enumerator.
- Salary sort is refused until one currency is selected, so PostgreSQL is not asked to order mixed units.

Offset pagination is the right tool here. Page 400 of 25 is still a cheap offset. Keyset pagination would matter at millions of rows, not at this population.

Measured on a laptop against the 10,000-employee development seed, warm, over `curl` to `bin/rails server`:

| Request | Time | Target |
|---|---|---|
| Employee list, page 1, sort by name | 12–17 ms | 500 ms |
| Employee list, search plus country, department, designation filters | 6–8 ms | 500 ms |
| Employee list, one currency, sort by annualized pay, page 40 | 17–26 ms | 500 ms |
| Dashboard | 69–99 ms | 1 s |
| Analytics grouped by designation | 25 ms | 1 s |

These are development-mode numbers, so production should be no slower. They are a spot check, not a load test.

## What to say if they ask about production

The limits and the order to name them are in [FUTURE.md](FUTURE.md). Short version: rate-limit login, lock `config.hosts`, move CSV import to a job, and leave the pay schema alone.

## Code style

RuboCop Rails Omakase passes. `config/initializers/devise.rb` is excluded because Devise generated it. Controllers do not grow domain rules. Money does not pass through `Float`. Request specs sign in with `POST /api/v1/session` and assert the money strings above, including the INR and JPY rollup in `spec/requests/dashboard_spec.rb`.

Tests cover behavior: revision order, hourly factors, the dashboard oracle, auth, and the employee list. They do not unit-test private methods.

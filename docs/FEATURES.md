# Features

**Status:** Implemented
**Related:** [REQUIREMENTS.md](REQUIREMENTS.md), [ARCHITECTURE.md](ARCHITECTURE.md), [DATA_MODEL.md](DATA_MODEL.md), [API.md](API.md)

This is the map of what the application does now. Financial rules stay in the data model and the API contract. This file says where that behavior lives and which planned pieces have a screen.

## Product

An HR manager signs in and works with about 10,000 employees across countries. Pay is stored as entered (`annual`, `monthly`, or `hourly`) and compared as annualized base pay. Totals, averages, and medians stay inside one currency. The only cross-currency figure is a labeled reporting-currency rollup that names the rate, the rate date, and how many people were skipped.

Money is `numeric` in PostgreSQL and a string in JSON. `annual_amount` is a generated column. Application code does not recompute it on write.

## Screens

The UI is React, TypeScript, Vite, and Bootstrap 5 CSS. There is no Bootstrap JavaScript. Routes:

| Path | Screen |
|---|---|
| `/` | Sign in. A signed-in user is sent to the employee list. |
| `/employees` | Search; filter by status, country, department, designation, and currency; sort; pages of 25. Export CSV uses the current filters. Links to add and import. |
| `/employees/new` | Create a person. Starting pay is optional. The form checks the same rules as the API before submit. |
| `/employees/import` | Upload a CSV (up to 5 MB). Shows created, updated, and failed counts and each failed row with its messages. |
| `/employees/:id` | Identity, compensation history, a form to append a revision, and the change history from the audit log. |
| `/employees/:id/edit` | Edit identity and employment status. Employee code is read-only. Pay is not edited here. |
| `/report` | Dashboard for an as-of date: headcount, native currency blocks, reporting rollup, country, department, and designation groups. Money is formatted with each currency's minor units. |

Dev login after seed: `hr@acme.test` / `password123`. Rails is `http://127.0.0.1:3000`. Vite is `http://localhost:5173` and proxies `/api`.

## API with no screen

These routes exist and the React app does not call them yet. Corrections, the audit list, and analytics have request specs. Organization settings and exchange rates do not yet.

- Compensation correction (`POST .../compensations/:id/corrections`)
- The organization-wide audit log list (the employee page shows one person's entries)
- `GET /api/v1/analytics/compensation` for country and department, and with a `currency` filter
- Organization settings
- Exchange-rate list and create

The report page calls `GET /api/v1/dashboard` and `GET /api/v1/analytics/compensation?group_by=designation`.

## Code map

ActiveRecord models stay in `app/models`: `Employee`, `CompensationRecord`, `ExchangeRate`, `AuditLog`, `User`, `Currency`, `Country`, `Department`, `Designation`, `OrganizationSetting`, and `Ability`. `MoneyStrings` stays in `app/models/concerns`.

Classes that are not ActiveRecord stay in `app/services`:

| Class | Role |
|---|---|
| `EmployeeQuery` | Filter, sort, and paginate the employee list. Loads current pay for the page in one query. |
| `CompensationReport` | Dashboard and analytics SQL. Grouped totals, not a Ruby sum over employees. |
| `EmployeeCsv` | Import validates every row, then writes valid rows. Export streams in batches of 500. |
| `WorkforceSeed` | Idempotent seed of reference data, rates, the HR user, and 10,000 employees. |
| `Paginates` | Shared Pagy offset pagination for list endpoints. |

`Employee#revise_compensation!` locks the employee, refuses an effective date that is not strictly later, closes the previous window, inserts the new row, and writes an audit log. `correct_compensation!` changes the contracted rate and leaves the effective window alone. There is no delete of compensation.

## Pagination

List endpoints use Pagy's `:offset` paginator (`pagy` ~> 43). The JSON contract is unchanged: `page` (default 1) and `per_page` (default 25, maximum 100), with `meta` of `page`, `per_page`, `total_count`, and `total_pages`. An empty list reports `total_pages` as 0. A non-positive page is treated as 1. Defaults live in `config/initializers/pagy.rb`.

## Exchange rates and CSV import

`exchange_rates` is one row per currency pair per date. The seed inserts 10 USD-base rows for 2026-01-01. It does not grow with headcount. `GET /exchange_rates` loads the matching rows and, when `as_of` is present, picks the latest row per pair in Ruby.

CSV import cannot be a single `insert_all`. A row may update identity, close the previous pay window, insert compensation, and write audit logs. `EmployeeCsv#prepare` looks up department, designation, country, currency, and the employee once per row. A file over 5 MB is refused before it is read.

Export prefixes a text cell that starts with `=`, `+`, `-`, `@`, tab, or carriage return with `'`, so a spreadsheet shows it as text instead of running it as a formula.

## Seed data

`WorkforceSeed` picks country, department, designation, and first name with a fixed-seed `Random`, so every run is identical but those columns are independent. Pay amounts are written on a US-dollar scale and converted to the pay currency with the seeded rate, so an Indian salary and a US salary are comparable after conversion.

## Tests

RSpec covers domain rules and HTTP behavior. Request specs sign in with `POST /api/v1/session`. Frontend tests use Vitest and Testing Library. Assert the money strings in [DATA_MODEL.md](DATA_MODEL.md). Do not test private methods.

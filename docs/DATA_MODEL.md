# Data Model

**Status:** Accepted design, not yet migrated
**Date:** 1 December 2026
**Related:** [REQUIREMENTS.md](REQUIREMENTS.md), [ARCHITECTURE.md](ARCHITECTURE.md), [API.md](API.md), [PLAN.md](PLAN.md)

This document is the schema contract. Migrations and query objects should implement it rather than reinterpret the dashboard metrics.

## 1. Metric

The number the product reports is **annualized base pay**.

It is the contracted base rate expressed as a year. It does not include bonus, commission, equity, allowances, or statutory extra payments such as a 13th month. Those are payroll concerns and are out of scope. Calling the figure "total annual compensation" would overclaim what the data contains.

Every total, average, and median uses annualized base pay, never the raw contracted amount, and never a mix of currencies.

## 2. Pay frequency

A compensation record stores the rate the HR manager entered, plus the frequency that gives that amount its unit.

| `pay_frequency` | Meaning of `amount` | Annualized base pay |
|---|---|---|
| `annual` | Yearly base salary | `amount` |
| `monthly` | Monthly base salary | `round(amount * 12, 4)` |
| `hourly` | Hourly base rate | `round(amount * weekly_hours * weeks_per_year, 4)` |

Rules:

- `weekly_hours` and `weeks_per_year` are required on hourly records and must be null on annual and monthly records. Salaried pay is not run through an hours assumption. A part-time monthly salary is already the contracted monthly amount; multiplying it by an FTE would count the reduction twice.
- Twelve months is the definition of a monthly contract in this system. It is not a policy setting.
- `weeks_per_year` defaults from organization settings at insert time and is then stored on the row. The default is `52.00`. A later change to the default applies only to new hourly records.
- `weekly_hours` has no silent default on the server. The UI may prefill `40.00`. The API rejects an hourly record that omits hours.
- Allowed ranges: `weekly_hours` greater than 0 and at most 80; `weeks_per_year` from 1.00 through 52.00, scale 2. The cap of 80 hours rejects accidental day counts without trying to encode local labor law.
- Rounding of the annualized result is half away from zero to 4 decimal places. PostgreSQL `round(numeric, 4)` does this. Application code must not use binary floating point at any step.

`annual_amount` is a stored generated column using that CASE expression, so a report cannot drift from the formula. History stays stable because the inputs live on the row.

Worked examples that tests should lock:

| Amount | Frequency | Weekly hours | Weeks / year | Annualized base pay |
|---|---|---|---|---|
| 180000.0000 USD | annual | null | null | 180000.0000 |
| 100000.5000 INR | monthly | null | null | 1200006.0000 |
| 25.5000 USD | hourly | 40.00 | 52.00 | 53040.0000 |
| 30.0000 EUR | hourly | 20.00 | 52.00 | 31200.0000 |

## 3. Currency

### 3.1 What is stored

Money is a decimal major-unit amount, `numeric(19, 4)`, plus an ISO 4217 code. Four decimal places cover dinar and fils subunits (3) with a spare digit and still fit yen. The currency's display exponent (0 for JPY, 2 for USD, 3 for KWD) is a presentation rule. Storage does not assume two fractional digits, and JSON numbers are not used for money because they are binary floats.

Currency codes are a reference table seeded with the currencies ACME actually uses. A code that is merely three letters is not enough; `US$` and `Rs` must fail validation.

### 3.2 Native totals are authoritative

For a population and an as-of date, group by `currency_code` and compute:

- `employee_count`
- `total_annual` = sum of `annual_amount`
- `average_annual` = arithmetic mean of `annual_amount`
- `median_annual` = `percentile_cont(0.5) WITHIN GROUP (ORDER BY annual_amount)`

`percentile_cont` interpolates. Two annualized amounts, 100 and 200, have median 150. That definition is part of the contract so the API and the tests agree. Average and median are then rounded half away from zero to 4 decimal places before they leave the database. Totals are already exact at scale 4 because each `annual_amount` is scale 4. At 10,000 employees the sum fits in `numeric(19, 4)`.

There is no query that sums `annual_amount` across different `currency_code` values and returns it as a total.

### 3.3 Reporting-currency rollup

Organization settings hold one `reporting_currency` (default `USD`). The rollup converts each included employee's annualized base pay into that currency.

**Rate meaning.** `exchange_rates.rate` is the number of reporting-currency units equal to 1 unit of `quote_currency`. To convert, multiply. An identity row (`quote_currency = reporting_currency`, `rate = 1`) is required so same-currency employees are not a special case.

**Rate selection.** For dashboard date `D`, use the row with the greatest `as_of` such that `as_of <= D`, matching `base_currency = reporting_currency` and `quote_currency = employee currency`. Do not use a rate dated after `D`. Do not call an external FX service while serving the request.

**Missing rate.** The employee remains in the native totals and in headcount. They are excluded from the rollup. The response carries `excluded_count` and must not invent a rate of 1.

**Rounding.** Convert and round **per employee**, then sum. Half away from zero to 4 decimal places:

```text
converted = round(annual_amount * rate, 4)
reporting_total = sum(converted)
```

Rounding after the sum would make the headline disagree with the sum of the rows behind it.

Worked fixture, rate as of 2026-12-01, source `seed`. These are assessment fixtures, not market quotes:

| Quote | Rate into USD |
|---|---|
| USD | 1 |
| INR | 0.012 |
| EUR | 1.08 |
| GBP | 1.27 |
| SGD | 0.74 |
| AED | 0.2723 |
| JPY | 0.0067 |
| BRL | 0.18 |
| CAD | 0.73 |
| AUD | 0.65 |

Example: monthly `100000.5000 INR` annualizes to `1200006.0000`. Times `0.012` is `14400.0720` USD after rounding to 4 decimal places. An employee paid `5000000 JPY` annual contributes `33500.0000` USD. Those two plus a `180000.0000` USD salary roll up to `227900.0720` USD, while the native totals stay three separate currency rows.

If the INR rate is absent, native totals are unchanged, the rollup is `213500.0000` USD, and `excluded_count` is 1.

### 3.4 What conversion is not

- It does not restate historical pay in today's money unless the caller passes that as-of date and the UI says so.
- It is not used to sort or filter the employee list unless the client asks for `reporting_annual_amount` and shows that the order is converted.
- Average and median in the native blocks are never computed on converted amounts. A converted average is a separate, labeled field on the rollup and only includes employees who had a rate.

## 4. Who is in the dashboard population

Employment status is `active`, `on_leave`, or `terminated`.

| Population | Who |
|---|---|
| Headcount, default | All three statuses, returned as separate counts |
| Pay statistics, default | `active` and `on_leave` (still employed) |
| Terminated | Excluded from pay statistics unless the client passes `employment_status=terminated` or `employment_status=all` |

An employed person with no compensation window covering the as-of date counts in headcount and in `missing_compensation_count`. They are absent from averages, medians, and totals. They are not treated as zero pay.

Default `as_of` is the database `current_date`.

## 5. Effective dating

Windows are half-open: `effective_on` inclusive, `superseded_on` exclusive. Null `superseded_on` means the row has not been superseded. It does **not** by itself mean "in force today." A future raise is stored by closing the previous row at the future date and leaving the new row open. Until that date, the previous row is still in force.

A row covers date `D` when:

```text
effective_on <= D AND (superseded_on IS NULL OR superseded_on > D)
```

Invariants, enforced in the database:

- `superseded_on` is null or strictly after `effective_on`.
- `(employee_id, effective_on)` is unique.
- At most one open row per employee: unique `(employee_id)` where `superseded_on IS NULL`.
- No overlapping windows per employee, using an exclusion constraint on `daterange(effective_on, superseded_on, '[)')`. This needs the `btree_gist` extension.

Revision transaction:

1. `SELECT` the employee `FOR UPDATE`.
2. Reject unless `effective_on` is strictly after every existing `effective_on` for that employee.
3. Set the open row's `superseded_on` to the new `effective_on`.
4. Insert the new open row.
5. Write the audit log in the same transaction.

The exclusion constraint is the backstop if two requests pass the read at the same time. v1 does not insert a rate into the middle of existing history. Correcting the past is an audited correction of that row's amount, currency, or hourly factors. A correction must not change `effective_on` or `superseded_on`.

Rows are not deleted.

## 6. Tables

Surrogate keys are `bigint`. The HR-facing identifier is `employees.employee_code`, which is immutable.

### 6.1 `organization_settings`

Singleton row (`id = 1` check).

| Column | Type | Notes |
|---|---|---|
| reporting_currency | char(3) | FK to currencies, default `USD` |
| default_weeks_per_year | numeric(4, 2) | Default `52.00`, used only when inserting hourly pay |
| default_weekly_hours | numeric(4, 2) | Default `40.00`, UI hint only, never applied server-side as a fallback |

### 6.2 `currencies`

| Column | Type | Notes |
|---|---|---|
| code | char(3) PK | ISO 4217 |
| name | text | |
| minor_unit_exponent | smallint | 0, 2, or 3. Display only |

Seed at least USD, INR, EUR, GBP, SGD, AED, JPY, BRL, CAD, AUD. JPY's exponent 0 is what proves the UI does not assume cents.

### 6.3 `countries`

| Column | Type | Notes |
|---|---|---|
| code | char(2) PK | ISO 3166-1 alpha-2 |
| name | text | |
| default_currency_code | char(3) | FK, suggestion when creating pay. Not a constraint on the compensation row |

Country and currency are independent. A German employee can be paid in EUR, and a remote employee in Germany can be paid in USD.

### 6.4 `departments` and `designations`

| Column | Type | Notes |
|---|---|---|
| id | bigint PK | |
| name | citext or text | Unique, case-insensitive |

Free-typed names fragment the group-by (`Engineering` / `engineering`). CSV import rejects unknown names instead of creating them.

### 6.5 `users`

| Column | Type | Notes |
|---|---|---|
| id | bigint PK | |
| email | citext | Unique |
| encrypted_password | varchar | Devise `database_authenticatable` (bcrypt). Not `has_secure_password`. |
| name | text | |
| role | text | v1 only `hr_manager` |

No employee login. Seed the first user from environment variables, not from a password committed in the repository.

### 6.6 `employees`

| Column | Type | Notes |
|---|---|---|
| id | bigint PK | |
| employee_code | text | Unique, immutable |
| first_name | text | Not null |
| last_name | text | Not null |
| email | citext | Unique |
| department_id | bigint | FK, not null |
| designation_id | bigint | FK, not null |
| country_code | char(2) | FK, not null |
| joined_on | date | Not null |
| status | text | `active`, `on_leave`, `terminated` |
| created_at / updated_at | timestamptz | |

Changing country does not change pay. A relocation that changes salary or currency is a separate compensation revision.

### 6.7 `compensation_records`

| Column | Type | Notes |
|---|---|---|
| id | bigint PK | |
| employee_id | bigint | FK, not null |
| amount | numeric(19, 4) | Greater than 0 |
| currency_code | char(3) | FK, not null |
| pay_frequency | text | `annual`, `monthly`, `hourly` |
| weekly_hours | numeric(4, 2) | See section 2 |
| weeks_per_year | numeric(4, 2) | See section 2 |
| annual_amount | numeric(19, 4) | Generated stored, not writable |
| effective_on | date | Not null |
| superseded_on | date | Null or after `effective_on` |
| created_by_id | bigint | FK users, not null |
| created_at | timestamptz | No `updated_at`. Corrections insert an audit row instead |

Check constraints encode the nullability rules in section 2 and `amount > 0`. Use text plus `CHECK`, not a native PostgreSQL enum. Enums are painful to extend from Rails.

### 6.8 `exchange_rates`

| Column | Type | Notes |
|---|---|---|
| id | bigint PK | |
| base_currency | char(3) | FK, the reporting side |
| quote_currency | char(3) | FK, the employee side |
| rate | numeric(20, 10) | Greater than 0 |
| as_of | date | Not null |
| source | text | `seed`, `manual`. Not a URL fetched at read time |
| created_by_id | bigint | FK users, null for seed |
| created_at | timestamptz | |

Unique `(base_currency, quote_currency, as_of)`.

### 6.9 `audit_logs`

Append-only.

| Column | Type | Notes |
|---|---|---|
| id | bigint PK | |
| actor_id | bigint | FK users, null only for seed |
| action | text | `employee.created`, `employee.updated`, `compensation.revised`, `compensation.corrected`, `exchange_rate.created`, `organization_settings.updated` |
| record_type | text | |
| record_id | bigint | |
| employee_id | bigint | Nullable denormalized filter |
| changeset | jsonb | `{ "field": ["before", "after"] }`. Money as decimal strings |
| created_at | timestamptz | |

No passwords, tokens, or raw request bodies.

## 7. Indexes and extensions

Extensions: `btree_gist` (exclusion constraint), `pg_trgm` (infix search), `citext` (case-insensitive unique names and emails).

| Index | Purpose |
|---|---|
| Unique `employees.employee_code`, unique `employees.email` | Identity |
| Btree `employees (status)`, `(country_code)`, `(department_id)`, `(designation_id)` | Filters |
| GIN trigram on `lower(first_name \|\| ' ' \|\| last_name \|\| ' ' \|\| email \|\| ' ' \|\| employee_code)` | HR search |
| Unique `(compensation_records.employee_id, effective_on)` | One rate per start date |
| Partial unique `(employee_id) WHERE superseded_on IS NULL` | One open row |
| GiST exclusion on employee id + half-open daterange | No overlap |
| Btree `(employee_id, effective_on DESC)` | History list |
| Partial btree `(currency_code, annual_amount) WHERE superseded_on IS NULL` | Helps "latest row" scans. Dashboard as-of queries that are not "today" still filter with the range predicate; at 10k rows a bitmap on employee status plus this index is enough |

Do not add a functional index that annualizes in SQL outside the generated column. The generated column is the only annualized value.

## 8. Scale

Expected volume for the assessment is 10,000 employees and roughly 1 to 3 compensation rows each, across about 10 countries and 10 currencies. That is well under a million rows.

Consequences:

- Offset pagination is acceptable and is what shipped (Pagy `:offset`). Cap `per_page` at 100. Keyset pagination is unnecessary at this size. The exchange-rate table is not part of this population: it is one row per currency pair per date.
- Dashboard aggregates are a single grouped SQL statement over the rows in force, joined to employees. Target under 1 second is comfortable if the query stays in the database.
- Employee list target under 500 ms includes the current compensation via one lateral lookup or a preload, not an N+1.
- CSV export streams with `find_each` or `COPY`. It does not build a 10,000-row Ruby array of full objects and then render it.
- No read replica, no Redis, no materialized view, no background rollup job in v1.
- Revisit a materialized reporting table only if a later population or a heavier as-of history scan misses the latency targets. The metric definitions above should stay the same if that happens.

## 9. Entity relationships

```mermaid
erDiagram
  users ||--o{ compensation_records : creates
  users ||--o{ audit_logs : acts
  departments ||--o{ employees : groups
  designations ||--o{ employees : titles
  countries ||--o{ employees : locates
  currencies ||--o{ compensation_records : denominates
  currencies ||--o{ exchange_rates : quotes
  employees ||--o{ compensation_records : earns
  employees ||--o{ audit_logs : concerns
  organization_settings }o--|| currencies : "reports in"
```

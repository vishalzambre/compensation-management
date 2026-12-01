# API Contract

**Status:** Accepted and implemented. Screen coverage is in [FEATURES.md](FEATURES.md).
**Base path:** `/api/v1`
**Date:** 1 December 2026
**Related:** [DATA_MODEL.md](DATA_MODEL.md), [PLAN.md](PLAN.md)

The React app is a client of this contract. It must render the currency blocks the server sends and must not sum them into its own grand total.

## 1. Conventions

- JSON, UTF-8. Timestamps are ISO 8601 in UTC. Dates are `YYYY-MM-DD`.
- Money and other decimals are **strings** (`"53040.0000"`), never JSON numbers. Annualized amounts and rates use the scale defined in the data model. The client formats display using `currencies.minor_unit_exponent`.
- Identifiers in the path are the bigint primary key, except where a route says otherwise. `employee_code` is a field, not the route key.
- Authenticated routes require an HR manager session. v1 has one role, `hr_manager`. There is no employee-facing token.
- Authentication is an HTTP-only session cookie (`SameSite=Lax`). Production serves the SPA and the API on one origin so the cookie is first-party and Rails CSRF protection applies. A bearer token in `localStorage` is not the v1 design.
- List endpoints use offset pagination, implemented with Pagy: `page` (default 1) and `per_page` (default 25, maximum 100). An empty list has `total_pages` 0. A non-positive page is treated as 1.

```json
{
  "data": [],
  "meta": { "page": 1, "per_page": 25, "total_count": 10000, "total_pages": 400 }
}
```

- Errors:

```json
{
  "error": {
    "code": "validation_failed",
    "message": "Compensation record is invalid.",
    "details": [{ "field": "weekly_hours", "message": "is required when pay frequency is hourly" }]
  }
}
```

| HTTP | `code` | When |
|---|---|---|
| 401 | `unauthenticated` | No session |
| 403 | `forbidden` | Authenticated but not an HR manager |
| 404 | `not_found` | Unknown id |
| 422 | `validation_failed` | Constraint or domain rule failed |
| 422 | `currency_required` | Salary sort or salary filter without a single currency |

Unknown query parameters are ignored. Unknown JSON fields on write are rejected with `validation_failed` so a client cannot think a typo was saved.

## 2. Session

| Method | Path | Body | Result |
|---|---|---|---|
| POST | `/session` | `{ "email", "password" }` | `200` and `{ "data": { "id", "email", "name", "role" } }`. Sets the session cookie |
| GET | `/session` | | Current user, or `401` |
| DELETE | `/session` | | `204`, clears the session |

Passwords are never returned. Login failure is `401` with code `unauthenticated` and a single message that does not say whether the email exists.

## 3. Dashboard

`GET /api/v1/dashboard`

| Query | Default | Notes |
|---|---|---|
| `as_of` | today | Date the compensation window must cover |
| `employment_status` | `employed` | `employed` means `active` and `on_leave`. Also `active`, `on_leave`, `terminated`, `all` |

`200` body. Field names are the contract. There is no `total_annual_compensation` field.

```json
{
  "data": {
    "as_of": "2026-12-01",
    "population": "employed",
    "headcount": { "active": 9800, "on_leave": 120, "terminated": 80 },
    "missing_compensation_count": 4,
    "native_totals": [
      {
        "currency": "USD",
        "employee_count": 4200,
        "total_annual": "512000000.0000",
        "average_annual": "121904.7619",
        "median_annual": "118000.0000"
      },
      {
        "currency": "INR",
        "employee_count": 3100,
        "total_annual": "3720000000.0000",
        "average_annual": "1200000.0000",
        "median_annual": "1100000.0000"
      }
    ],
    "reporting_total": {
      "currency": "USD",
      "total_annual": "94840000.0000",
      "average_annual": "9721.3115",
      "included_count": 9756,
      "excluded_count": 160,
      "rate_as_of": "2026-12-01",
      "methodology": "Per employed employee with a compensation window covering as_of: convert annualized base pay using the latest exchange rate whose as_of is on or before the dashboard as_of, round half away from zero to 4 decimal places, then sum. Employees with no rate are excluded from this object and remain in native_totals."
    },
    "by_country": [],
    "by_department": []
  }
}
```

`native_totals` is sorted by `currency` ascending. It omits currencies with zero employees in the population. `reporting_total.average_annual` is the mean of the per-employee converted amounts and is null when `included_count` is 0. `reporting_total.total_annual` is `"0.0000"` when nobody was included, and `excluded_count` still explains why.

`by_country` and `by_department` use the same native grouping, one entry per group:

```json
{
  "key": "IN",
  "label": "India",
  "employee_count": 1200,
  "missing_compensation_count": 1,
  "by_currency": [
    {
      "currency": "INR",
      "employee_count": 1180,
      "total_annual": "1416000000.0000",
      "average_annual": "1200000.0000",
      "median_annual": "1100000.0000"
    },
    {
      "currency": "USD",
      "employee_count": 19,
      "total_annual": "2850000.0000",
      "average_annual": "150000.0000",
      "median_annual": "145000.0000"
    }
  ]
}
```

A country paid in two currencies appears once, with two `by_currency` rows. The client must not collapse those rows.

`reporting_total.methodology` is returned on every response so the UI can show it without hard-coding a second copy of the rule. The sentence above is the canonical text.

This endpoint is one SQL-backed read model. It is not assembled by loading all employees into the API process.

## 4. Analytics

`GET /api/v1/analytics/compensation`

Same population and as-of parameters as the dashboard, plus:

| Query | Notes |
|---|---|
| `group_by` | Required. `country`, `department`, or `designation` |
| `currency` | Optional. When present, each group has a single native block in that currency and groups with no such employees are omitted |

The response `data` is the array shape of `by_country` (with `key` equal to the country code, department id, or designation id). Dashboard distribution and this endpoint call the same query object so the numbers cannot diverge.

## 5. Employees

### 5.1 List

`GET /api/v1/employees`

| Query | Notes |
|---|---|
| `q` | Infix match on full name, email, and employee code |
| `country` | ISO alpha-2 |
| `department_id`, `designation_id` | |
| `status` | `active`, `on_leave`, `terminated` |
| `currency` | Restricts to people whose in-force compensation uses this currency |
| `sort` | `name`, `joined_on`, `country`, `department`. Prefix `-` for descending. Default `name` |
| `sort=annual_amount` | Requires `currency`. Orders by annualized base pay inside that one currency |
| `sort=reporting_annual_amount` | Orders by the converted amount. Employees with no rate sort last. The response meta includes the same `reporting_currency` and `rate_as_of` |

Each element includes the compensation in force on optional `as_of` (default today), or `current_compensation: null` when none exists.

```json
{
  "id": 1,
  "employee_code": "ACME-000001",
  "first_name": "Ada",
  "last_name": "Lovelace",
  "email": "ada@acme.example",
  "department": { "id": 1, "name": "Engineering" },
  "designation": { "id": 4, "name": "Staff Engineer" },
  "country": { "code": "DE", "name": "Germany" },
  "joined_on": "2022-04-01",
  "status": "active",
  "current_compensation": {
    "id": 10,
    "amount": "8000.0000",
    "currency": "EUR",
    "pay_frequency": "monthly",
    "weekly_hours": null,
    "weeks_per_year": null,
    "annual_amount": "96000.0000",
    "effective_on": "2025-04-01",
    "superseded_on": null
  }
}
```

`current_compensation.amount` is the contracted rate. `annual_amount` is the normalized figure. The list shows both so a monthly salary is not mistaken for an annual one.

### 5.2 Create, show, update

| Method | Path | Notes |
|---|---|---|
| POST | `/employees` | Creates the person and, optionally, the first compensation record in one transaction. Compensation fields live under `compensation`. `201` returns the employee including `current_compensation` |
| GET | `/employees/:id` | Employee, compensation in force today, and `compensation_count` |
| PATCH | `/employees/:id` | Identity and org fields only. `employee_code` is immutable. Pay is not updated here. Country changes do not alter compensation |

Create without `compensation` is valid. That person contributes to `missing_compensation_count` until a record exists.

## 6. Compensation

| Method | Path | Notes |
|---|---|---|
| GET | `/employees/:id/compensations` | Every row, `effective_on` descending. Not paged in v1; history per person stays short. Includes future rows |
| POST | `/employees/:id/compensations` | A revision. Body is amount, currency, pay_frequency, weekly_hours, weeks_per_year, effective_on. `201` returns the new row. Closes the previous open row at `effective_on` |
| POST | `/employees/:id/compensations/:compensation_id/corrections` | Audited correction of amount, currency, and hourly factors. Cannot change dates. `200` returns the row. Historical rows may be corrected; the effective window stays put |

Revision errors, all `422`:

| Condition | Detail |
|---|---|
| `effective_on` is not after the latest existing `effective_on` | Overlap or backfill. v1 does not splice history |
| Hourly and `weekly_hours` or `weeks_per_year` missing | Required factors |
| Annual or monthly with hours or weeks present | Factors are only meaningful for hourly pay |
| `amount` missing, zero, or negative | |
| Unknown currency | |
| Employee row locked and the exclusion constraint trips | Treated as validation_failed, not as a 500 |

No `PATCH` of a compensation record and no `DELETE`. The generated `annual_amount` is not accepted from the client. If the client sends it, the field is unknown and the request is rejected.

A revision response includes both the closed previous window and the new row so the client does not have to guess what was superseded:

```json
{
  "data": {
    "record": {},
    "superseded": { "id": 10, "effective_on": "2025-04-01", "superseded_on": "2026-04-01" }
  }
}
```

`superseded` is null when this is the employee's first record.

## 7. Reference data, rates, and settings

| Method | Path | Notes |
|---|---|---|
| GET | `/departments`, `/designations`, `/countries`, `/currencies` | Full small lists, no pagination |
| GET | `/organization_settings` | Reporting currency and hourly defaults |
| PATCH | `/organization_settings` | Changes defaults for **future** hourly inserts and the currency of **future** rollups. Does not recompute stored `annual_amount` |
| GET | `/exchange_rates?quote_currency=&as_of=` | Rates. `as_of` returns the rate that would be selected on that date, per quote currency |
| POST | `/exchange_rates` | `{ base_currency, quote_currency, rate, as_of, source }`. `source` is `manual`. Duplicate triple is `422` |

Rates are insert-only in v1. A wrong rate is superseded by inserting a later `as_of`. Dashboard reads pick the latest `as_of` on or before the requested date, so a newer row replaces an older one for later dates without a delete or an update.

## 8. Audit

`GET /api/v1/audit_logs?employee_id=&page=&per_page=`

Newest first. Each item:

```json
{
  "id": 1,
  "action": "compensation.revised",
  "actor": { "id": 1, "name": "HR Manager" },
  "record_type": "CompensationRecord",
  "record_id": 11,
  "employee_id": 1,
  "changeset": {
    "amount": [null, "8500.0000"],
    "currency": [null, "EUR"],
    "pay_frequency": [null, "monthly"],
    "annual_amount": [null, "102000.0000"],
    "effective_on": [null, "2026-04-01"]
  },
  "created_at": "2026-12-01T09:00:00Z"
}
```

A correction's changeset contains before and after for the fields that changed, including `annual_amount`. A revision's changeset describes the new row; the previous row's new `superseded_on` is included as `previous_superseded_on`.

## 9. CSV

### 9.1 Export

`GET /api/v1/exports/employees.csv`

Same filters as the employee list, including `as_of`, without pagination. Streamed. Columns:

```text
employee_code,first_name,last_name,email,department,designation,country_code,joined_on,status,amount,currency,pay_frequency,weekly_hours,weeks_per_year,annual_amount,effective_on,superseded_on
```

Money columns are decimal strings. People without compensation in force have empty compensation columns. The file does not contain a total row, which would invite a spreadsheet user to sum mixed currencies.

A text cell (code, names, email, department, designation) that starts with `=`, `+`, `-`, `@`, tab, or carriage return is written with a leading `'`. Spreadsheets show it as text and do not evaluate it as a formula.

### 9.2 Import

`POST /api/v1/imports/employees` as `multipart/form-data` field `file`. A missing file, a file over 5 MB, missing columns, or malformed CSV is a `422` `validation_failed` and nothing is written.

The CSV uses the export columns except `annual_amount` and `superseded_on`, which are server-owned. `department` and `designation` are names and must already exist. Unknown department, designation, country, or currency fails that row.

Processing:

- Parse and validate every row first.
- Valid rows are written in batches of 500, each batch in a transaction.
- A invalid row does not roll back valid rows.
- Re-importing an existing `employee_code` updates identity fields and, when compensation columns are present, creates a revision using the CSV `effective_on`. It does not overwrite the open compensation row in place.

`200` body:

```json
{
  "data": {
    "created": 10,
    "updated": 2,
    "failed": 1,
    "errors": [{ "row": 4, "messages": ["currency is not a known ISO code"] }]
  }
}
```

Row numbers are 1-based data rows, excluding the header. The response lists at most the first 100 errors and sets `failed` to the full count.

## 10. Guarantees the client can rely on

- `native_totals[].total_annual` for a currency equals the sum of `annual_amount` for employed people in force on `as_of` in that currency, within numeric scale 4.
- `reporting_total.total_annual` equals the sum of per-employee `round(annual_amount * selected_rate, 4)` for included people.
- `reporting_total.included_count + reporting_total.excluded_count + missing_compensation_count` equals the employed headcount (`active + on_leave`) when `population` is `employed`.
- `average_annual` and `median_annual` are null when `employee_count` is 0, and are otherwise computed only from that currency's `annual_amount` values.
- Two concurrent revisions for the same employee cannot both stay open. One receives `422`.

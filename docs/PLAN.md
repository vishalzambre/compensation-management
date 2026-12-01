# Implementation Plan

**Status:** Implemented. Current behavior and file locations are in [FEATURES.md](FEATURES.md). The commit sequence below is the history of how it was built.
**Date:** 1 December 2026
**Related:** [REQUIREMENTS.md](REQUIREMENTS.md), [ARCHITECTURE.md](ARCHITECTURE.md), [DATA_MODEL.md](DATA_MODEL.md), [API.md](API.md)

## Goal

Ship a compensation system an ACME HR manager can use for about 10,000 employees in multiple countries: effective-dated pay history, annualized base pay, and a dashboard that stays honest about currency.

## Out of scope

Payroll, tax, benefits, employee self-service, approval workflows, microservices, a live FX provider, AI query features, and any unlabeled sum of mixed-currency amounts. Details are in the requirements and the architecture record.

## Decisions this plan depends on

These are already accepted. Implementation should not reopen them inside a feature commit.

1. **Annualized base pay** is the only figure totals, averages, and medians use. Raw annual, monthly, and hourly amounts are never averaged together. Formula and worked examples: [DATA_MODEL.md](DATA_MODEL.md) sections 1–2.
2. **Native totals are authoritative.** One block per ISO currency. The reporting-currency figure is a labeled rollup: per-employee `round(annual_amount * rate, 4)`, then sum, with an exclusion count when a rate is missing. Oracle: [DATA_MODEL.md](DATA_MODEL.md) section 3.3.
3. **Hourly factors are snapshotted on the row.** Organization defaults do not rewrite history. Salaried records do not store hours.
4. **History is half-open and non-overlapping.** The row in force on a date is not "the row with a null end date." A future revision can already be open while an older row still covers today.
5. **Money is `numeric`, serialized as strings.** No floats in Ruby, PostgreSQL, or JSON.
6. **Aggregates run in PostgreSQL on each request.** No dashboard cache at 10,000 employees.
7. **One origin.** HTTP-only session cookie. Passwords are Devise `database_authenticatable` (bcrypt). CanCanCan authorizes `hr_manager`.

Country and currency are independent. A person in Germany may be paid in USD. Moving country does not change pay; a new compensation row does.

## Scale

The assessment population is 10,000 employees, a few compensation versions each, and about ten countries and currencies. That is a small PostgreSQL database if access patterns are deliberate.

| Path | How it stays small |
|---|---|
| Dashboard | One grouped query over rows in force on `as_of`, joined to employed people. No Ruby `Enumerable#sum` over the population. |
| Employee list | Page size capped at 100. Current pay loaded with the page (lateral join or preload), never per row. |
| Search | Trigram index for infix name, email, and employee code. |
| Sort by pay | Allowed only inside one currency, or explicitly by the converted reporting amount. A mixed-currency salary sort is a `422`. |
| CSV | Streamed. No totals footer. |
| Revisions | Employee row locked `FOR UPDATE`, then the exclusion constraint. Concurrent raises cannot both stay open. |
| Cache | Omitted. A stale pay total is a worse bug than a few dozen milliseconds of aggregation. |

Revisit indexing only if a measured dashboard or list request misses the targets in the requirements (500 ms list, 1 s dashboard). Do not add Redis, a read replica, or a materialized view speculatively.

The seed should spread employees across the ten fixture currencies, use all three pay frequencies, give some people a prior compensation row, and leave a handful without current pay so `missing_compensation_count` is real. Exchange rates are the fixture table in the data model, including the USD identity rate. JPY must appear, so the UI cannot assume two decimal places.

## Commit sequence

Each commit is one reviewable step, leaves the automated tests green, and does not depend on a later commit to make sense. Schema lands before the code that reads it. The HTTP contract lands before React. Application code is not part of the documentation commit.

Approximate size is the review budget, not a line quota.

### 1. Design baseline

Docs only: requirements clarifications, architecture record, data model, API contract, this plan.

Safe alone because nothing executable changes. Later commits are reviewed against these rules.

### 2. Rails API skeleton

`Gemfile`, API-only Rails app, PostgreSQL, RSpec, a health check.

Does: boot the app and run an empty test suite against Postgres.
Safe alone because there is no domain behavior to strand.
Depends on: commit 1.

### 3. Schema

Migrations for the extensions, tables, checks, generated `annual_amount`, exclusion constraint, and indexes in [DATA_MODEL.md](DATA_MODEL.md). Plus a schema spec that asserts the constraints exist. No controllers.

Safe alone because old code is the empty skeleton, which does not read these tables. New tables are unused.
Depends on: commit 2.

### 4. Domain model

ActiveRecord models, the revision and correction transactions, annualization examples from the data model as model specs, overlap and hourly-factor validations. Factories. Reference-data seed for currencies, countries, departments, and designations only — not 10,000 employees.

Safe alone because the behavior is reachable from tests and not yet from HTTP.
Depends on: commit 3.

### 5. Session

`POST/GET/DELETE /api/v1/session`, password digest, cookie session, request specs for success and failed login.

Safe alone because compensation routes do not exist yet. The cookie is unused by any pay endpoint.
Depends on: commit 4 (users table and model).

### 6. Employees API

List, create, show, update, pagination, search, and the currency-required sort rule. Request specs. Authenticated.

Safe alone because pay revisions are not exposed yet. Create may still accept the first compensation record, since that uses the domain transaction from commit 4 and is part of the employee contract.
Depends on: commit 5.

### 7. Compensation API

History, revision, audited correction. Request specs for the overlap rule, hourly factors, and immutability of the effective window on correction. No delete route.

Safe alone because the dashboard can still be absent. Records are already valid.
Depends on: commit 6.

### 8. Rates, settings, dashboard, analytics

Exchange-rate insert, organization settings, `GET /dashboard`, `GET /analytics/compensation`. Request specs encode the INR/JPY/USD oracle: three native totals, the `227900.0720` USD rollup, and the excluded-rate case (`213500.0000`, `excluded_count` 1). Same query object for dashboard groups and analytics.

This is the commit that defines the product's financial behavior. Keep CSV and React out of it.
Depends on: commit 4. It does not need the employee UI. It does need auth from commit 5. Sequence it after commit 7 so fixtures and request helpers already exist.

### 9. CSV import and export

Streaming export without a total row. Import validates all rows, writes valid rows in batches of 500, and returns row errors. Specs for an unknown currency and a mixed file.
Depends on: commit 7.

### 10. Scale seed

Idempotent seed of 10,000 employees and the fixture rates. A spec or rake check asserts the count, that more than one currency exists, and that a dashboard request does not issue a query per employee.
Depends on: commit 8 for the rate rows and dashboard, commit 4 for the model. Run after commit 9 if import and seed share writers; otherwise it can follow commit 8.

### 11. React shell

Shipped as Vite, TypeScript, Bootstrap 5 CSS, session login, and the router in [FEATURES.md](FEATURES.md). Money stays a string in the API client. Tailwind and shadcn/ui were not used.
Depends on: commit 5 being available to call. Can be developed against the session contract before later endpoints exist.

### 12. Employee and compensation screens

List, filters, create, detail, revision, history. Tests that a monthly amount and its annualized amount both render, and that an hourly form requires hours.
Depends on: commits 6, 7, and 11.

### 13. Dashboard screen

Renders one block per `native_totals` entry and the reporting rollup with methodology, rate date, and excluded count. No client-side sum across `native_totals`. Distribution lists do not collapse a country that has two currencies. Tests cover a two-currency payload.
Depends on: commits 8 and 11.

### 14. Deployment

Production config for one origin, environment-provided HR user, PostgreSQL, seed instructions, and a short runbook in `docs/DEPLOYMENT.md`. This is the first commit that should contain deploy steps, written when the paths above actually exist.

## Test oracle

Do not invent a second set of friendly round numbers in tests. Use the tables in [DATA_MODEL.md](DATA_MODEL.md):

- `100000.5000` INR monthly → `1200006.0000` annualized → `14400.0720` USD at rate `0.012`
- `25.5000` USD hourly at 40 × 52 → `53040.0000`
- `5000000` JPY annual → `33500.0000` USD at rate `0.0067`
- Those INR and JPY amounts plus `180000.0000` USD → reporting total `227900.0720` USD
- Same population without the INR rate → `213500.0000` USD and `excluded_count` 1
- Median of annualized 100 and 200 → `150.0000`

Ruby specs for the revision transaction and request specs for the dashboard both assert these strings.

## Risks

| Risk | What we do |
|---|---|
| UI adds a grand total "for the layout" | The API has no such field. The dashboard test loads two currencies and expects two blocks. |
| `superseded_on IS NULL` used as "current" | Model method `in_force_on(date)` uses the half-open predicate. Dashboard tests include a future revision that must not affect today's total. |
| Floats sneak in through JSON | Contract tests parse money with a decimal type, not `to_f`. |
| Generated column and a Ruby formula diverge | Ruby does not recompute `annual_amount` for writes. Specs read the database-generated value. |
| Import creates misspelled departments | Unknown department, designation, country, and currency fail the row. |
| Correction mistaken for a raise | Correction endpoint cannot change `effective_on` or `superseded_on`. Audit changeset stores before and after. |

## Next step

The sequence above has shipped. Start from [FEATURES.md](FEATURES.md) when changing the app. Two plan lines were superseded during implementation: authentication is Devise, and the UI is Bootstrap CSS.

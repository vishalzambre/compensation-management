# Future scope

**Status:** Not built. These are the production follow-ups, in the order to name them if the interview asks what comes next.

None of these change the pay rules. Annualized base pay, per-currency totals, and the half-open compensation window stay as they are.

## What to say first

At 10,000 employees the list, the dashboard, and the export are already the right shape. The next work is deployment hardening and the import path, not a new schema and not a cache of salary totals.

If they ask for the order:

1. Rate-limit login.
2. Lock `config.hosts` to the real hostname.
3. Move CSV import to a background job and load reference data once.
4. Leave the compensation schema alone.

## TODO

### Rate-limit sign-in

`POST /api/v1/session` has no throttle and no lockout. The failure message already hides whether the email exists. A public deployment would limit attempts per IP and per email.

Say: the password check is safe to talk about; the missing piece is abuse control, not a different hash.

### Lock the production host

`config.hosts` in `config/environments/production.rb` is still commented out. Production should allow only the real hostname so a forged `Host` header is rejected. The health check at `/up` can stay excluded.

### Move CSV import off the request

`EmployeeCsv#import` validates every row, then saves valid rows inside the web request. `prepare` looks up department, designation, country, currency, and the employee once per row.

The write stays one row at a time on purpose. A row may update identity, close the previous pay window, insert compensation, and write an audit log. `insert_all` would skip those rules.

A large import would be a background job. The job would load departments, designations, countries, and currencies once, then keep the same per-row revision. This is not on the employee-list or dashboard path.

### Keep exchange rates in Ruby until the table grows

`GET /exchange_rates` loads the matching rows and, when `as_of` is present, picks the latest row per pair in Ruby. The table is one row per currency pair per date. The seed is 10 rows. A monthly update is about 120 rows a year.

A window function is the follow-up only after a long daily history exists. It is not a performance fix for this data.

### Stay on one origin for the session cookie

The session is an HTTP-only `SameSite=Lax` cookie. There is no CSRF token. Lax cookies are not sent on a cross-site POST, and CORS is disabled, so a foreign site cannot call the API with the cookie.

That depends on the React app and the Rails API staying on one origin. Splitting them means a new choice: `SameSite=None` plus CSRF, or a bearer token that JavaScript can read. The current choice is the cookie.

### Check `users.role` in the database

`Ability` allows only `hr_manager`. Rails validates the role. The `users` table does not. A row inserted outside the app could store another role, and `Ability` would deny it. Pay amount, employment status, pay frequency, and the compensation window already have database checks. A `CHECK` on `role` would match that pattern when a second role exists.

### Drop the redundant compensation index

`compensation_records (employee_id)` repeats the left-most column of the unique `(employee_id, effective_on)` index. Lookups by employee already use that unique index. Dropping the extra index is cleanup, not a scale fix.

### Screens for API routes that already exist

The API has these routes and the React app does not call them yet:

- Compensation correction
- The organization-wide audit log (each employee page shows that person's entries)
- Organization settings
- Exchange-rate list and create

They are admin and data-repair tasks, not the HR manager's daily path. Headcount counts every status. Pay totals follow `employment_status`, which defaults to employed people (`active` and `on_leave`).

### Pagination only if the population changes

Offset pagination with a maximum `per_page` of 100 is enough for 10,000 employees. Keyset pagination is the follow-up if the list grows into the millions. Do not add it speculatively.

## Explicitly not next

- A cache or materialized view of compensation totals. It would go stale on every revision.
- A live foreign-exchange provider. Rates stay as stored rows so a dashboard number can be reproduced.
- Summing mixed currencies into one unlabeled total.
- Microservices. One Rails application is the right size for this population.

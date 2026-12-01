# Architecture Decision Record (ADR-001)

**Title:** Technology and Architecture Selection
**Status:** Accepted
**Date:** 1 December 2026

## Context

ACME requires a web-based compensation management platform supporting approximately 10,000 employees across multiple countries.

The system requires relational data integrity, historical salary tracking, reporting, secure access and a maintainable frontend/backend architecture.

## Decisions

### 1. Modular Monolith Instead of Microservices

**Decision:** Use a single Rails application with clearly separated business domains.

**Reasoning:**
- 10,000 employees do not justify distributed infrastructure.
- Easier development, debugging and deployment.
- Database transactions remain straightforward.
- Business domains can be extracted into services later if necessary.

### 2. PostgreSQL Instead of SQLite

**Decision:** PostgreSQL.

**Reasoning:**
- Strong relational constraints and transactional guarantees.
- Better support for concurrent access.
- Advanced indexing and aggregation capabilities.
- Production-like environment for demonstrating engineering fundamentals.

### 3. Separate React Frontend and Rails API

**Decision:** React with TypeScript communicating through REST APIs.

**Reasoning:**
- Clear separation of presentation and business logic.
- Reusable frontend components.
- Independently testable backend and frontend.
- Easier future extension to additional clients.

### 4. Effective-Dated Compensation Records

**Decision:** Store each pay change as a new compensation record with a half-open effective window. Historical rows are immutable. PostgreSQL rejects overlapping windows for the same employee. A data-entry mistake on an existing row can be corrected in place only through an audited correction that does not change that row's effective window.

**Reasoning:**
- Preserves salary history.
- Enables historical reporting on a chosen as-of date.
- A database constraint, not only application code, prevents two rates from being in force at once.
- Audit logs keep corrections explainable without pretending a correction was a raise.

### 5. Currency-Aware Compensation Reporting

**Decision:** Store the contracted amount and its ISO 4217 currency. Totals, averages, and medians are always computed inside one currency, on annualized base pay. A cross-currency total exists only as a reporting-currency rollup: each annualized amount is multiplied by a stored exchange rate, rounded per employee, then summed. The response includes the rate date, the rate source, and the count of employees skipped because no rate exists. There is no unlabeled grand total.

**Reasoning:**
- Employees work across multiple countries, and several countries can share or not share a currency.
- Adding 80,000 USD to 2,400,000 INR produces a number with no business meaning.
- Grouping by currency stays correct even when the rate table is empty.
- A labeled rollup still answers "what is this workforce worth in the reporting currency?" without hiding the method.
- Rates live in a table seeded for the assessment, not in a live FX call and not as constants buried in a query.

### 6. Database-Level Analytics

**Decision:** Perform filtering, aggregation and pagination in PostgreSQL. Dashboard figures are computed on each request. Do not cache compensation totals in v1.

**Reasoning:**
- Avoid loading all 10,000 employees into application memory.
- Ten thousand employees and a few compensation rows each are a small PostgreSQL workload when the current-row predicate and group-by columns are indexed.
- A cache of money totals becomes another source of truth and goes stale the moment a revision is saved.
- Streaming CSV export and paged employee lists keep request memory flat.

### 7. AI Integration

**Decision:** Keep AI-powered natural-language analytics as an optional extension, not a dependency of core functionality.

**Reasoning:**
- Core compensation data must remain accurate regardless of AI availability.
- AI-generated answers must be backed by validated database queries.
- Prevent unrestricted model-generated SQL against sensitive employee data.
- Avoid exposing employee-level salary information unnecessarily.

### 8. One Pay-Frequency Model

**Decision:** Every compensation record is `annual`, `monthly`, or `hourly`. Analytics never average those raw amounts together. They use annualized base pay:

- annual = amount
- monthly = amount × 12
- hourly = amount × weekly hours × weeks per year

Weekly hours and weeks per year are stored on the hourly record. Monthly and annual records do not carry an hours assumption. Changing the organization default later does not rewrite existing rows.

**Reasoning:**
- A monthly salary, an annual salary, and an hourly rate are different units.
- Snapshotting the hourly factors keeps history stable when policy defaults change.
- Salaried part-time pay is already the contracted amount; multiplying it by hours again would double-prorate it.

### 9. Devise, CanCanCan, and a Session Cookie

**Decision:** HR managers sign in with Devise (`database_authenticatable`, bcrypt). CanCanCan allows a user whose role is `hr_manager` to manage resources and denies everyone else. The API sets an HTTP-only `SameSite=Lax` session cookie. Production serves the React app and the Rails API on one origin. The browser does not store a bearer token.

**Reasoning:**
- Devise is the maintained Rails login library. One role does not need a second authentication implementation.
- CanCanCan keeps the allow/deny rule in one Ability class.
- A first-party cookie keeps the session out of JavaScript.
- Split origins would force `SameSite=None` or a bearer token. The deployment constraint is the simpler security boundary.

## Trade-offs

| Decision | Trade-off |
|---|---|
| Modular monolith | Less independent scaling than microservices, but significantly simpler operations. |
| React + Rails API | Requires maintaining separate frontend and backend builds. |
| PostgreSQL | Slightly more setup than SQLite, but better production relevance. |
| Salary history | Additional data modelling and query complexity, but stronger auditability. |
| Currency-aware reporting | More complex reporting, but prevents misleading financial comparisons. |
| Reporting-currency rollup | Requires a rate table and explicit exclusions, but gives leadership one labeled number. |
| Pay-frequency normalization | Hourly records need hours and a weeks-per-year factor, but averages become comparable. |
| No dashboard cache | Each dashboard request hits the database, which is acceptable at this scale and avoids stale pay figures. |
| Devise session cookie | The SPA and API deploy as one origin. That is a deploy constraint, and it avoids tokens in local storage. |
| AI as optional | Less impressive initially than AI-first design, but protects data correctness. |

## Future Considerations

- Role-based access control with multiple HR roles.
- Compensation approval workflows.
- An external FX feed writing into the existing exchange-rate table. The table and the conversion rules are in scope now; a network provider is not.
- Payroll and HRIS integrations.
- Advanced AI-assisted compensation insights.

### 10. ActiveRecord Models and Plain Service Objects

**Decision:** Persistence and pay transitions stay on ActiveRecord models. Query, report, CSV, and seed objects live in `app/services` and are not models.

**Reasoning:**
- A class that does not map to a table should not sit beside `Employee` and `CompensationRecord`.
- The pay rules remain on `Employee`, where the lock, the window close, and the audit row happen together.

Pay-frequency formulas, rounding, schema, and the HTTP contract are specified in [DATA_MODEL.md](DATA_MODEL.md) and [API.md](API.md). What is built, and which of those routes have a screen, is in [FEATURES.md](FEATURES.md). The commit sequence is in [PLAN.md](PLAN.md).

**Final decision:** Prioritize correctness, maintainability, data security and demonstrable performance over unnecessary infrastructure complexity.

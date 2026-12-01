# Employee Compensation Management System
**Product Requirements & Architecture Decisions**

**Working name:** Compensation Management System
**Version:** 1.0
**Status:** Accepted. The built application is described in [FEATURES.md](FEATURES.md).
**Target user:** ACME HR Manager

---

## 1. Product Goal

Build a centralized, web-based employee compensation management system that replaces spreadsheet-based salary management for ACME, an organization with approximately 10,000 employees across multiple countries.

The system should enable HR managers to manage employee compensation securely, maintain historical salary records, and gain meaningful insights into how the organization compensates its workforce.

The primary objective is to transform salary data from manually maintained spreadsheets into reliable, searchable and actionable business information.

## 2. Scope & Features

### P0 – Core Features (Must Have)

1. **Dashboard & Overview**
   - Display employed headcount, plus average, median, and total **annualized base pay**.
   - Annualized base pay is the contracted base rate normalized to a year. It excludes bonuses, equity, allowances, and country-specific extra payments such as a 13th month.
   - Totals, averages, and medians are calculated **per currency**. The dashboard must not add amounts across currencies.
   - A single cross-currency figure is allowed only as a labeled reporting-currency rollup that names the rate source, the rate date, and how many employees were excluded because a rate was missing.
   - Show compensation distribution by country and department using the same rules.

2. **Employee Management**
   - Create, view, update and manage employee records.
   - Store employee ID, name, email, department, designation, country, joining date and employment status.
   - Support search, filtering, sorting and pagination.

3. **Compensation Management**
   - Maintain the contracted amount, ISO currency, and pay frequency (`annual`, `monthly`, or `hourly`).
   - Normalize those rates to annualized base pay with one formula: annual stays as entered, monthly is amount × 12, hourly is amount × weekly hours × weeks per year. Hours are stored on hourly records and are never assumed for salaried records.
   - Support salary revisions with effective dates.
   - Preserve historical compensation records. A new rate is a new row. Overlapping effective periods are rejected.
   - Display current and historical compensation, including the original rate and the annualized amount.

4. **Compensation Analytics**
   - Analyze annualized base pay by country, department, and designation.
   - Compare average and median inside a single currency.
   - Cross-currency comparison uses the documented exchange-rate table and is labeled as converted. Employees with no rate stay in the native totals and drop out of the converted total.

5. **Data Management**
   - Seed the application with 10,000 realistic employee records.
   - Support CSV import and export.
   - Validate imported records and report invalid rows.

6. **Security & Auditability**
   - HR manager authentication and authorization.
   - Record salary changes with timestamps and user attribution.
   - Protect sensitive employee compensation information.

### P1 – Additional Features (If Time Permits)

- Natural-language compensation queries, such as "Which department has the highest average salary?"
- Advanced compensation distribution reports.
- Salary benchmarking and outlier identification.
- Improved bulk employee management.

## 3. Deliberately Out of Scope

| Feature | Reason |
|---|---|
| Payroll processing | The objective is salary data management, not calculating or distributing employee payments. |
| Tax calculations | Country-specific tax rules introduce unnecessary complexity. |
| Benefits administration | Not essential to the core compensation management problem. |
| Employee self-service portal | The primary persona is the HR manager. |
| Complex approval workflows | Can be introduced later if organizational requirements demand them. |
| Microservices architecture | Adds operational complexity without a demonstrated need at 10,000 employees. |
| Live foreign-exchange provider | Dashboard numbers must be reproducible from data in the database. Rates are stored rows, not a network call. |
| One unlabeled total across currencies | Adding amounts in different currencies does not answer how the organization pays people. |

These exclusions keep the initial product focused on solving the stated problem while leaving room for future expansion.

## 4. Architecture & Technical Decisions

| Layer | Technology | Reason |
|---|---|---|
| Backend | Ruby on Rails API, Devise, CanCanCan | Rails conventions, a session cookie, and one authorization rule for the HR manager. |
| Frontend | React + TypeScript + Vite | Component-based UI with type safety and fast development. |
| Database | PostgreSQL | Relational integrity, indexing, aggregations and transactional consistency. |
| UI components | Bootstrap 5 CSS | Simple tables and forms. No Bootstrap JavaScript and no separate component kit. |
| Backend tests | RSpec | Reliable unit and request-level testing. |
| Frontend tests | Vitest + React Testing Library | Fast and deterministic component testing. |
| Deployment | Render / Railway | Simple deployment and managed PostgreSQL for the assessment. |

### Architectural Principles

- Start with a modular monolithic Rails application rather than microservices.
- Separate employee, compensation, analytics and authentication responsibilities.
- Use REST APIs between React and Rails.
- Store monetary values using fixed-precision decimal types, never floating-point types.
- Maintain salary history using effective-dated compensation records.
- Apply database indexes to frequently queried fields.
- Use pagination and database-level aggregation to support 10,000 employees efficiently.
- Keep authentication, authorization and audit logging at the backend.
- Use transactions to ensure consistency when updating employee compensation.

## 5. Key Data Model

- **User:** HR manager authentication and access.
- **Employee:** Employee identity, department, designation, country, and employment status.
- **CompensationRecord:** Contracted amount, currency, pay frequency, hourly factors, derived annualized base pay, and a half-open effective window.
- **ExchangeRate:** Rate of one source currency into the organization reporting currency on a given date.
- **OrganizationSettings:** Reporting currency and the default hourly annualization factors applied to new records.
- **AuditLog:** Tracks changes to sensitive employee and compensation information.

An employee can have many compensation records over time. Their windows must not overlap. The record in force on a date is the one whose window contains that date, which may differ from the latest scheduled row. The full rules, constraints, and worked examples are in [DATA_MODEL.md](DATA_MODEL.md). The HTTP contract is in [API.md](API.md).

## 6. Non-Functional Requirements

- Support at least 10,000 employee records.
- Employee listing and filtering should have a target response time below 500 ms under normal assessment conditions.
- Dashboard analytics should aim for a response time below 1 second.
- Enforce server-side validation and authorization.
- Avoid N+1 database queries.
- Ensure salary data is never exposed to unauthorized users.
- Maintain deterministic automated tests.
- Provide reproducible database seeding and setup instructions.

Performance targets are initial engineering objectives, to be validated through testing rather than assumed.

## 7. Success Criteria

The assessment is successful when:

1. An HR manager can manage employee and compensation records through the web interface.
2. Salary revisions preserve historical information.
3. Search, filtering and pagination work correctly across 10,000 seeded employees.
4. Dashboard analytics return accurate annualized base pay, grouped by currency, with any cross-currency total labeled by the conversion methodology in [DATA_MODEL.md](DATA_MODEL.md).
5. Core business logic and API behavior have meaningful automated test coverage.
6. The application is deployed and accessible through a working URL.
7. Architecture decisions, AI usage and development progress are documented through incremental Git commits.

---

**Product principle:** Build a reliable compensation data platform first. Add intelligence and advanced automation only after the underlying data is accurate, secure and trustworthy.

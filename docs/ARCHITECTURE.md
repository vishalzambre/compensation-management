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

**Decision:** Store salary changes as new compensation records rather than updating historical salary values.

**Reasoning:**
- Preserves salary history.
- Enables historical reporting.
- Supports future compensation analysis.
- Provides an auditable record of changes.

### 5. Currency-Aware Compensation Reporting

**Decision:** Store original salary amount and ISO currency code.

**Reasoning:**
- Employees work across multiple countries.
- Directly adding different currencies produces misleading results.
- Initial analytics will group results by currency.
- Cross-currency comparisons can be introduced later using documented exchange-rate sources and conversion dates.

### 6. Database-Level Analytics

**Decision:** Perform filtering, aggregation and pagination in PostgreSQL.

**Reasoning:**
- Avoid loading all 10,000 employees into application memory.
- Reduce network transfer.
- Improve response time and scalability.
- Keep reporting calculations consistent.

### 7. AI Integration

**Decision:** Keep AI-powered natural-language analytics as an optional extension, not a dependency of core functionality.

**Reasoning:**
- Core compensation data must remain accurate regardless of AI availability.
- AI-generated answers must be backed by validated database queries.
- Prevent unrestricted model-generated SQL against sensitive employee data.
- Avoid exposing employee-level salary information unnecessarily.

## Trade-offs

| Decision | Trade-off |
|---|---|
| Modular monolith | Less independent scaling than microservices, but significantly simpler operations. |
| React + Rails API | Requires maintaining separate frontend and backend builds. |
| PostgreSQL | Slightly more setup than SQLite, but better production relevance. |
| Salary history | Additional data modelling and query complexity, but stronger auditability. |
| Currency-aware reporting | More complex reporting, but prevents misleading financial comparisons. |
| AI as optional | Less impressive initially than AI-first design, but protects data correctness. |

## Future Considerations

- Role-based access control with multiple HR roles.
- Compensation approval workflows.
- Exchange-rate integration.
- Payroll and HRIS integrations.
- Advanced AI-assisted compensation insights.

**Final decision:** Prioritize correctness, maintainability, data security and demonstrable performance over unnecessary infrastructure complexity.

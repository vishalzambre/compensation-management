# How AI was used

**Related:** [REQUIREMENTS.md](REQUIREMENTS.md), [PLAN.md](PLAN.md), [FEATURES.md](FEATURES.md), [project skill](../.cursor/skills/compensation-management/SKILL.md)

The brief asked for AI to be used on purpose. AI wrote most of the text and code in this repository. I set the rules it had to follow, chose the libraries, and rejected changes that did not pay for themselves. Correctness does not depend on trusting the generated code, because the rules are enforced by the database and by tests whose expected numbers were fixed before any code existed.

## Tools

| Tool | Used for |
|---|---|
| ChatGPT | First drafts of [REQUIREMENTS.md](REQUIREMENTS.md) and [ARCHITECTURE.md](ARCHITECTURE.md) from the assessment PDF. |
| Cursor agent | The data model, API contract, and plan; the Rails and React code; specs; code review; checking the running app in a browser; commits and pull requests. |
| Docs and a project skill as context | `docs/` and `.cursor/skills/compensation-management/SKILL.md` tell the agent what is built and which rules it must not reopen. They are kept current so a new session starts from the same rules. |

## Design before code

The first three commits are documents only. Before any Rails code, I asked for:

- **Money rules.** Dashboard totals must not be a plain sum of salaries across countries. They are either per currency or a labeled conversion that names the rate and the people it skipped.
- **One pay-frequency model.** Annual, monthly, and hourly pay are different units, so they are compared only as annualized base pay.
- **Schema and API contract first,** so that later commits implement a written contract instead of inventing one.

[DATA_MODEL.md](DATA_MODEL.md) fixes the expected numbers, such as `100000.5000` INR monthly becoming `1200006.0000` a year and `14400.0720` USD. The specs assert those exact strings, so generated SQL is checked against figures that were written by hand before the code.

## Decisions I made, not the AI

| AI draft or suggestion | What I chose | Why |
|---|---|---|
| `has_secure_password` login | Devise for login, CanCanCan for authorization | Maintained libraries; one place for the allow and deny rule. |
| Tailwind with shadcn/ui | Bootstrap 5 CSS only | Simple tables and forms; no component kit to learn or maintain. |
| Hand-written pagination | Pagy | A small, well-known gem instead of custom code. |
| A SQL window function for the exchange-rate lookup, which I first picked from the agent's options | Discarded the change and kept the Ruby lookup. The trigger for revisiting it is recorded in [FUTURE.md](FUTURE.md). | Before committing, I asked how big the table gets. It holds one row per currency pair per date: about 10 rows after seed, and about 120 a year with monthly updates. The rewrite added complexity for no measurable gain. |
| Bulk `insert_all` for CSV import | Row-by-row saves | A row may close a pay window and write an audit entry. `insert_all` would skip both. |
| Duplicate API calls on the home page treated as a bug | Left as is | It was React StrictMode re-running effects in development only. Production makes each call once. |

Other instructions shaped the code throughout: a simple table UI with no over-engineering; tests of behavior, not private methods; classes that are not ActiveRecord moved to `app/services`; RDoc on new methods; and one logical change per commit.

## Mistakes caught in review

I asked the agent to compare the build against the PDF and our own requirements, then to use the running app instead of trusting its own summary. That found:

- **Missing P0 screens.** Edit employee, CSV import, list filters, and change history existed only as API routes. They were added in [#5](https://github.com/vishalzambre/compensation-management/pull/5).
- **A false claim in the docs.** [FEATURES.md](FEATURES.md) said every API-only route had request specs. Several did not. Specs were added for the audit log and analytics, and the doc now names the two routes that still have none: organization settings and exchange rates.
- **Seed data that hid bugs.** Countries, departments, and designations were assigned in lockstep, so India plus Finance returned no one. Pay also ignored currency, so India averaged about 650 USD a year. Both are now covered by the seed spec.
- **A form bug.** A saved pay revision still showed "Something went wrong." because the form was reset after the browser event had expired.
- **Hardening gaps.** CSV export could carry spreadsheet formulas, and import had no size limit. Both were fixed in [#4](https://github.com/vishalzambre/compensation-management/pull/4).

## Guardrails that do not depend on the AI being right

- PostgreSQL computes `annual_amount` as a generated column. Ruby never recomputes it.
- An exclusion constraint rejects overlapping pay windows. `CHECK` constraints reject bad amounts, statuses, and hourly factors.
- Money is `numeric` in the database and a string in JSON. It never passes through a float.
- CI runs RuboCop, RSpec, the frontend tests, and a typecheck on every pull request.
- Response times were measured against the 10,000-employee seed, not assumed. The results are in [TECHNICAL.md](TECHNICAL.md).

## What I would do differently

Ask for a browser check of each screen against realistic data earlier. The seed problems surfaced only when filters were clicked by hand, after the screens were built.

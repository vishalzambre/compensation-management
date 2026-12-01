# Demo recording

Playwright drives the HR walkthrough and saves a video. The recording kept in git is [recordings/compensation-demo.webm](recordings/compensation-demo.webm): about two and a half minutes, 1280×800. A new run writes to `output/`, which is gitignored, and leaves that file in place.

The walkthrough signs in as the seeded HR manager, searches and filters the employee list, sorts annualized pay inside one currency, revises pay, edits the person, adds a hire, imports [fixtures/demo-import.csv](fixtures/demo-import.csv), and opens the report on a future as-of date.

## Run

From the repository root, with PostgreSQL running and the Ruby and frontend dependencies already installed:

```sh
./playwright/record.sh
```

The script drops and recreates `compensation_management_demo`, seeds 10,000 employees, starts Rails on port 3001 and Vite on port 5174, installs Playwright on the first run, records, then stops those two servers. The development database is not used. Seeding takes a few minutes. The first run also downloads Chromium.

`DEMO_DATABASE_URL`, `DEMO_RAILS_PORT`, and `DEMO_VITE_PORT` override the database and the two ports. Vite reads the same port variables from `frontend/vite.demo.config.ts`.

To keep a new take, copy the file printed at the end over `recordings/compensation-demo.webm`.

## Record against servers you already started

`npm run record` in this directory only drives the browser. It opens `DEMO_BASE_URL`, which defaults to `http://localhost:5174`, and expects a freshly seeded database. The script creates employees and a pay revision, so a second pass against the same data fails those steps. `record.sh` resets the database before it records.

## Sample CSV

`fixtures/demo-import.csv` has three rows. The first two are valid. The third names a department the seed does not create (`Marketing`) and a currency that is not an ISO code (`XYZ`). The import saves the valid rows and reports that row number.

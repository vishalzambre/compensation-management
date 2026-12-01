# Compensation management

HR managers record employee pay across countries. Totals stay in each currency. A reporting-currency figure is shown only with the stored exchange rate, the rate date, and a count of people who could not be converted.

What is built, and the design rules behind it, is in [docs/FEATURES.md](docs/FEATURES.md). How AI tools were used, and where they were overruled, is in [docs/AI_USAGE.md](docs/AI_USAGE.md).

Annual, monthly, and hourly contracts are stored as entered and compared as annualized base pay.

## Setup

```sh
bundle install
bin/rails db:prepare
HR_MANAGER_EMAIL=hr@acme.test HR_MANAGER_PASSWORD=password123 bin/rails db:seed
bin/dev
```

The seed loads 10,000 employees. `bin/dev` starts the processes listed in `Procfile.dev`: the Rails API on port 3000 and the Vite dev server on port 5173, which forwards `/api` requests to Rails. It installs the frontend's npm packages the first time it runs. It uses [Overmind](https://github.com/DarthSim/overmind) if that is installed (`brew install overmind`). Otherwise it uses Foreman, and installs the gem if it is missing.

Open http://localhost:5173 and sign in with the email and password from the seed command.

## Tests

```sh
bundle exec rspec
cd frontend && npm test
```

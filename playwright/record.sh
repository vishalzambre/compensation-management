#!/usr/bin/env bash
# Reset a throwaway database, start Rails and Vite on their own ports, record
# the walkthrough, then stop those servers. The development database is not used.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

database_url="${DEMO_DATABASE_URL:-postgres:///compensation_management_demo}"
rails_port="${DEMO_RAILS_PORT:-3001}"
vite_port="${DEMO_VITE_PORT:-5174}"
base_url="http://127.0.0.1:${vite_port}"

export DEMO_RAILS_PORT="$rails_port"
export DEMO_VITE_PORT="$vite_port"
export DEMO_BASE_URL="$base_url"

if curl -sf -o /dev/null "http://127.0.0.1:${rails_port}/up" || curl -sf -o /dev/null "$base_url"; then
  echo "Port ${rails_port} or ${vite_port} is already in use. Stop that process before recording." >&2
  exit 1
fi

echo "Resetting the demo database. Seeding 10,000 employees takes a few minutes."
set +e
drop_output="$(DATABASE_URL="$database_url" bin/rails db:drop 2>&1)"
drop_status=$?
set -e
if [[ "$drop_status" -ne 0 && "$drop_output" != *"does not exist"* ]]; then
  printf '%s\n' "$drop_output" >&2
  exit "$drop_status"
fi

DATABASE_URL="$database_url" bin/rails db:prepare
DATABASE_URL="$database_url" \
  HR_MANAGER_EMAIL=hr@acme.test \
  HR_MANAGER_PASSWORD=password123 \
  bin/rails db:seed

mkdir -p tmp/pids log
DATABASE_URL="$database_url" bin/rails server -p "$rails_port" -P tmp/pids/demo.pid > log/demo-rails.log 2>&1 &
rails_pid=$!

(
  cd frontend
  npx vite --config vite.demo.config.ts > ../log/demo-vite.log 2>&1
) &
vite_pid=$!

cleanup() {
  kill "$vite_pid" "$rails_pid" 2>/dev/null || true
  if [[ -f tmp/pids/demo.pid ]]; then
    kill "$(cat tmp/pids/demo.pid)" 2>/dev/null || true
    rm -f tmp/pids/demo.pid
  fi
}
trap cleanup EXIT

echo "Waiting for Rails on ${rails_port} and Vite on ${vite_port}."
ready=0
for _ in $(seq 1 90); do
  if curl -sf -o /dev/null "http://127.0.0.1:${rails_port}/up" && curl -sf -o /dev/null "$base_url"; then
    ready=1
    break
  fi
  sleep 1
done
if [[ "$ready" -ne 1 ]]; then
  echo "The demo servers did not start. See log/demo-rails.log and log/demo-vite.log." >&2
  exit 1
fi

cd playwright
if [[ ! -d node_modules/playwright ]]; then
  npm install
fi
npx playwright install chromium
node record.mjs

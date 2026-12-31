#!/usr/bin/env bash
# Asks every service for something, through the site. It changes nothing.
#
#   smoke.sh <address of the site>
set -euo pipefail

readonly site="$1"
readonly attempts=30

# Expects a success whose content has a given text.
expect() {
  local path="$1" text="$2"
  if ! curl --fail --silent --max-time 60 "$site$path" | grep --text -- "$text" > /dev/null; then
    echo "FAIL $path" >&2
    exit 1
  fi
  echo "ok   $path"
}

months="$(curl --fail --silent --retry "$attempts" --retry-delay 1 --retry-all-errors "$site/api/months")"
month="${months#*\"current\":\"}"
month="${month%%\"*}"

expect / '<title>FinTrack</title>'
expect /historico '<title>FinTrack</title>'
expect /api/session email
expect "/api/transactions?month=$month" summary
expect /api/goals summary
expect /api/months/forecast starting_cents
expect /api/accounts '\['
expect /api/transfers '\['
expect /api/transactions/upcoming expenses
expect /api/transactions/prices basket
expect "/api/budgets/$month" "$month"
expect "/api/reports/months/$month" %PDF
expect /api/reports/history %PDF
expect /api/backup fintrack-backup

#!/usr/bin/env bash
# Checks the chart, and that it asks for the version of this repository.
#
#   check-chart.sh <version> <chart>
set -euo pipefail

readonly version="$1"
readonly chart="$2"

helm lint --quiet --strict "$chart" --values "$chart/ci/values.yaml"
rendered="$(helm template fintrack "$chart" --values "$chart/ci/values.yaml")"

# Up to the end of the version: v5 is not v54.
if ! grep --quiet --extended-regexp -- "/fintrack:$version([\"[:space:]]|$)" <<< "$rendered"; then
  echo "the chart does not use $version: change appVersion in $chart/Chart.yaml" >&2
  exit 1
fi

#!/usr/bin/env bash
# Checks the chart, and that it asks for the versions tested together.
#
#   check-chart.sh <versions file> <chart>
set -euo pipefail

readonly versions_file="$1"
readonly chart="$2"

helm lint --quiet --strict "$chart" --values "$chart/ci/values.yaml"
rendered="$(helm template fintrack "$chart" --values "$chart/ci/values.yaml")"

while read -r name version || [[ -n "$name" ]]; do
  # Up to the end of the version: v4 is not v46.
  if ! grep --quiet --extended-regexp -- "/$name:$version([@\"[:space:]]|$)" <<< "$rendered"; then
    echo "the chart does not use $name $version" >&2
    exit 1
  fi
done < "$versions_file"

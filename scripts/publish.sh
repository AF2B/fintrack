#!/usr/bin/env bash
# Sends the images that "make install" built to a registry.
#
#   publish.sh <versions file> <registry>
set -euo pipefail

readonly versions_file="$1"
readonly registry="$2"

while read -r name version || [[ -n "$name" ]]; do
  docker tag "$name:local" "$registry/$name:$version"
  docker push --quiet "$registry/$name:$version"
done < "$versions_file"

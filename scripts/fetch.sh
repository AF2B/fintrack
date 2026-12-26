#!/usr/bin/env bash
# Brings every service, in the version that this platform was tested with.
#
#   fetch.sh <versions file> <directory>
#
# The first run clones. Another one only moves to the pinned version, and stops
# at a repository with changes that were not committed.
set -euo pipefail

readonly versions_file="$1"
readonly directory="$2"
readonly origin="${FINTRACK_ORIGIN:-https://github.com/AF2B}"

mkdir -p "$directory"
while read -r name version || [[ -n "$name" ]]; do
  target="$directory/$name"
  if [[ ! -d "$target/.git" ]]; then
    git clone --quiet "$origin/$name.git" "$target"
  fi
  if [[ -n "$(git -C "$target" status --porcelain)" ]]; then
    echo "$target has changes that were not committed" >&2
    exit 1
  fi
  git -C "$target" fetch --quiet --tags origin
  git -C "$target" checkout --quiet --detach "$version"
  echo "$name $version"
done < "$versions_file"

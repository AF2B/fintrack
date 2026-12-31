#!/usr/bin/env bash
# Brings the program of a version, checked against the digest published with it.
#
#   fetch.sh <version> <directory>
set -euo pipefail

readonly version="$1"
readonly directory="$2"
readonly name="fintrack-$version-linux-x86_64.tar.gz"
readonly release="https://github.com/AF2B/fintrack/releases/download/$version"

mkdir -p "$directory"
if ! curl --fail --silent --show-error --location --retry 3 --output-dir dist \
  --remote-name "$release/$name" --remote-name "$release/$name.sha256"; then
  echo "$version has no program to download. Build it with: make binary" >&2
  exit 1
fi
(cd dist && sha256sum --check --quiet "$name.sha256")
tar --extract --gzip --strip-components=1 --file "dist/$name" --directory "$directory"
echo "$directory"

#!/usr/bin/env bash
# Brings the site that the program carries, checked against its digest.
#
#   site.sh <file with the version and the digest> <archive>
set -euo pipefail

readonly archive="$2"
read -r version digest < "$1"

curl --fail --silent --show-error --location --retry 3 --output "$archive.part" \
  "https://github.com/AF2B/fintrack-web/releases/download/$version/fintrack-site.tar.gz"
sha256sum --check --quiet <<< "$digest  $archive.part"
mv "$archive.part" "$archive"
echo "site $version"

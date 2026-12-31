#!/usr/bin/env bash
# Packs a program, and writes its digest beside it.
#
#   package.sh <version> <directory>
set -euo pipefail

readonly version="$1"
readonly directory="$2"
readonly name="fintrack-$version-linux-x86_64"

tar --create --gzip --file "dist/$name.tar.gz" --sort=name --owner=0 --group=0 --numeric-owner \
  --transform "s,^\.,$name," --directory "$directory" .
(cd dist && sha256sum "$name.tar.gz" > "$name.tar.gz.sha256")
echo "dist/$name.tar.gz"

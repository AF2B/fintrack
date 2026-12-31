#!/usr/bin/env bash
# Runs inside of the container that scripts/build-binary.sh starts.
set -euo pipefail

readonly options=(--builddir=/build --enable-executable-static --flags=static)

# The code is read-only, and even this command writes where it runs.
(cd /tmp && cabal update)

cd /source
cabal build exe:fintrack "${options[@]}"
install --strip "$(cabal list-bin exe:fintrack "${options[@]}")" /output/fintrack

# The service of the reports pins the version of Typst and the fonts.
installer="$(find /build/src -path '*/scripts/install-typst.sh' -print -quit)"
reporting="$(dirname "$(dirname "$installer")")"
"$installer" /output
mkdir -p /output/fonts
cp "$reporting"/fonts/* /output/fonts/
cp /source/LICENSE /output/

chown -R "$OWNER" /output

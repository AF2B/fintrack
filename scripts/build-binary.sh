#!/usr/bin/env bash
# Builds the program with everything inside of it, so that it runs on any Linux, and puts
# what the reports need beside it: Typst and the fonts.
#
#   build-binary.sh <directory>
#
# The compiler runs in a container with Alpine, whose C library can go inside a program.
# Two volumes keep what was compiled, so the next build is short.
set -euo pipefail

readonly directory="$1"
readonly compiler=fintrack-compiler:local

docker build --tag "$compiler" --file compiler/Dockerfile compiler
mkdir -p "$directory"
docker run --rm \
  --volume "$PWD:/source:ro" \
  --volume "$PWD/$directory:/output" \
  --volume fintrack-compiler-store:/root/.local/state/cabal \
  --volume fintrack-compiler-build:/build \
  --env "OWNER=$(id --user):$(id --group)" \
  "$compiler" /source/compiler/build.sh
"$directory/fintrack" version

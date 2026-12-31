#!/usr/bin/env bash
# Sends the image that "make image" built to a registry.
#
#   publish.sh <version> <registry>
set -euo pipefail

readonly image="$2/fintrack:$1"

docker tag fintrack:local "$image"
docker push --quiet "$image"

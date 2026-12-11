#!/usr/bin/env bash
# Usage: scripts/delete-all.sh <BUCKET_NAME>
#
# Deletes everything with one command: first the API stack
# (scripts/delete-api.sh), then the website bucket (scripts/delete-site.sh).
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <BUCKET_NAME>"
  exit 1
fi
export AWS_PAGER=""

cd "$(dirname "$0")/.."

scripts/delete-api.sh
scripts/delete-site.sh "$1"

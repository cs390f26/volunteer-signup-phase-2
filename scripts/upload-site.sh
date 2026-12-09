#!/usr/bin/env bash
# Usage: scripts/upload-site.sh <API_BASE_URL> <BUCKET_NAME>
# Uploads ui/ to the S3 website bucket with config.js pointed at the ALB.
set -euo pipefail

if [ $# -ne 2 ]; then
  echo "Usage: $0 <API_BASE_URL> <BUCKET_NAME>"
  exit 1
fi
API_URL="${1%/}"   # strip a trailing slash so API_BASE + "/events" doesn't become //events
BUCKET="$2"

# Run from the repo root no matter where the script is called from
cd "$(dirname "$0")/.."

# Copy ui/ to a temp dir so the committed config.js is never modified
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT   # clean up even if the upload fails
cp -R ui/. "$TMP"

# Overwrite config.js in the copy with the production API address
echo "const API_BASE = \"$API_URL\";" > "$TMP/config.js"

# Upload; --delete removes files from the bucket that no longer exist locally

aws s3 sync "$TMP" "s3://$BUCKET" --delete

echo "Site: http://$BUCKET.s3-website-us-east-1.amazonaws.com"
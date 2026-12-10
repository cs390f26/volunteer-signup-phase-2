#!/usr/bin/env bash
# Usage: scripts/delete-site.sh <BUCKET_NAME>
#
# Deletes the S3 website bucket created by scripts/create-site.sh, including
# every file in it. This does not touch the API deployment; delete that with
# scripts/delete-api.sh.
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <BUCKET_NAME>"
  exit 1
fi
BUCKET="$1"
REGION=us-east-1

# --force empties the bucket first; S3 refuses to delete a bucket with files in it.
aws s3 rb "s3://$BUCKET" --region "$REGION" --force

echo "Deleted bucket $BUCKET"

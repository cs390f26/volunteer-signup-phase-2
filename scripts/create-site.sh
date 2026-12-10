#!/usr/bin/env bash
# Usage: scripts/create-site.sh <BUCKET_NAME>
#
# Creates the S3 bucket that serves the pages as a public static website. The
# bucket is separate from the API deployment (scripts/deploy-api.sh): it is not
# in the CloudFormation stack, and deleting the stack does not delete it.
#
# The bucket starts empty. Upload the pages with scripts/upload-site.sh.
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <BUCKET_NAME>"
  exit 1
fi
BUCKET="$1"
REGION=us-east-1

# Bucket names are shared by every AWS account, so this fails if the name is taken.
aws s3api create-bucket --region "$REGION" --bucket "$BUCKET" >/dev/null

# New buckets block public access. Turn that off so the bucket policy below
# is allowed to make the pages readable.
aws s3api put-public-access-block --region "$REGION" --bucket "$BUCKET" \
  --public-access-block-configuration \
  BlockPublicAcls=false,IgnorePublicAcls=false,BlockPublicPolicy=false,RestrictPublicBuckets=false

# Serve the bucket as a website, with index.html as the home page.
aws s3 website "s3://$BUCKET" --region "$REGION" --index-document index.html

# Let anyone read the files. This allows no upload, delete, or listing.
aws s3api put-bucket-policy --region "$REGION" --bucket "$BUCKET" --policy "{
  \"Version\": \"2012-10-17\",
  \"Statement\": [{
    \"Sid\": \"PublicReadForWebsite\",
    \"Effect\": \"Allow\",
    \"Principal\": \"*\",
    \"Action\": \"s3:GetObject\",
    \"Resource\": \"arn:aws:s3:::$BUCKET/*\"
  }]
}"

echo "Site: http://$BUCKET.s3-website-$REGION.amazonaws.com"

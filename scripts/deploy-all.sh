#!/usr/bin/env bash
# Usage: scripts/deploy-all.sh <BUCKET_NAME> [GIT_BRANCH]
#
# Deploys everything with one command by running the other scripts in order:
#   1. scripts/deploy-api.sh    creates the API stack (DynamoDB, ALB, ASG)
#   2. scripts/create-site.sh   creates the website bucket, if it does not exist yet
#   3. scripts/upload-site.sh   uploads the pages with the load balancer address
# The bucket stays separate from the stack; this script only runs both steps.
set -euo pipefail

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
  echo "Usage: $0 <BUCKET_NAME> [GIT_BRANCH]"
  exit 1
fi
BUCKET="$1"
BRANCH="${2:-main}"
REGION=us-east-1
STACK_NAME=volunteer-signup-api
export AWS_PAGER=""

cd "$(dirname "$0")/.."

scripts/deploy-api.sh "$BRANCH"

# Read the load balancer address from the stack's output.
DNS_NAME=$(aws cloudformation describe-stacks \
  --region "$REGION" \
  --stack-name "$STACK_NAME" \
  --query "Stacks[0].Outputs[?OutputKey=='LoadBalancerDNSName'].OutputValue" \
  --output text)

# The bucket outlives the stack, so it may already exist from an earlier deploy.
if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
  echo "Bucket $BUCKET already exists; reusing it"
else
  scripts/create-site.sh "$BUCKET"
fi

scripts/upload-site.sh "http://$DNS_NAME" "$BUCKET"

echo "API:  http://$DNS_NAME (wait a few minutes, then curl http://$DNS_NAME/health)"
echo "Site: http://$BUCKET.s3-website-$REGION.amazonaws.com"

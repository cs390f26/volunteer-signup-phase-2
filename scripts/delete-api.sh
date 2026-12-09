#!/usr/bin/env bash
# Usage: scripts/delete-api.sh
#
# Deletes the API deployment created by scripts/deploy-api.sh: the Auto Scaling
# group and its instances, the load balancer, the security groups, and the
# DynamoDB tables, including all the data stored in them.
#
# The S3 website bucket is not part of the stack and is not deleted.
set -euo pipefail

REGION=us-east-1
STACK_NAME=volunteer-signup-api

echo "Deleting stack $STACK_NAME"
aws cloudformation delete-stack \
  --region "$REGION" \
  --stack-name "$STACK_NAME"

echo "Waiting for the stack to finish deleting (a few minutes)"
aws cloudformation wait stack-delete-complete \
  --region "$REGION" \
  --stack-name "$STACK_NAME"

echo "Deleted stack $STACK_NAME"

#!/usr/bin/env bash
# Usage: scripts/deploy-api.sh [GIT_BRANCH]
#
# Creates the API deployment as one CloudFormation stack: the DynamoDB tables,
# the security groups, the load balancer, and the Auto Scaling group with its
# instances (see deploy/cloudformation.yaml). Prints the API address when the
# stack is complete.
#
# Instances install the code from GitHub, so push GIT_BRANCH (default: main)
# first. The S3 website bucket is not part of this stack; upload the pages
# with scripts/upload-site.sh.
set -euo pipefail

REGION=us-east-1
STACK_NAME=volunteer-signup-api
BRANCH="${1:-main}"

cd "$(dirname "$0")/.."

# The load balancer and the instances go in the default VPC, in the default
# subnets of two Availability Zones.
VPC_ID=$(aws ec2 describe-vpcs \
  --region "$REGION" \
  --filters Name=is-default,Values=true \
  --query 'Vpcs[0].VpcId' \
  --output text)

SUBNET_A=$(aws ec2 describe-subnets \
  --region "$REGION" \
  --filters Name=default-for-az,Values=true Name=availability-zone,Values=us-east-1a \
  --query 'Subnets[0].SubnetId' \
  --output text)

SUBNET_B=$(aws ec2 describe-subnets \
  --region "$REGION" \
  --filters Name=default-for-az,Values=true Name=availability-zone,Values=us-east-1b \
  --query 'Subnets[0].SubnetId' \
  --output text)

echo "Creating stack $STACK_NAME from branch $BRANCH"
aws cloudformation create-stack \
  --region "$REGION" \
  --stack-name "$STACK_NAME" \
  --template-body file://deploy/cloudformation.yaml \
  --parameters \
    ParameterKey=VpcId,ParameterValue="$VPC_ID" \
    ParameterKey=SubnetIdA,ParameterValue="$SUBNET_A" \
    ParameterKey=SubnetIdB,ParameterValue="$SUBNET_B" \
    ParameterKey=GitBranch,ParameterValue="$BRANCH" \
  --output text

echo "Waiting for the stack to finish creating (a few minutes)"
aws cloudformation wait stack-create-complete \
  --region "$REGION" \
  --stack-name "$STACK_NAME"

DNS_NAME=$(aws cloudformation describe-stacks \
  --region "$REGION" \
  --stack-name "$STACK_NAME" \
  --query "Stacks[0].Outputs[?OutputKey=='LoadBalancerDNSName'].OutputValue" \
  --output text)

echo "API: http://$DNS_NAME"
echo "The first instance is still installing the app. Give it a few minutes, then:"
echo "  curl http://$DNS_NAME/health"

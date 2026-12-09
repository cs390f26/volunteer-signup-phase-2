#!/bin/bash
# EC2 user-data script for one Volunteer Signup API instance on Amazon Linux 2023.
#
# Installs the application code and its configuration, then starts gunicorn.
# The Events, Roles, and Shifts tables already exist in Amazon DynamoDB (the
# CloudFormation stack creates them), so this script does not create them and
# does not install a database. It does not upload the pages either; those are
# the files in ui/, served from the S3 website bucket.
#
# The launch template in deploy/cloudformation.yaml downloads this file from
# GitHub and runs it with the branch name as its only argument. Cloud-init runs
# it once as root on the first boot of each instance; output goes to
# /var/log/cloud-init-output.log.

# Exit on error, undefined variable, or failure in a pipeline.
set -euo pipefail

BRANCH="${1:-main}"
REPO_URL="https://github.com/cs390f26/volunteer-signup-phase-2.git"
APP_USER=ec2-user
APP_DIR=/home/$APP_USER/volunteer-signup-phase-2

# --- Packages ---------------------------------------------------------------
dnf install -y python3.12 git

# --- Application code -------------------------------------------------------
git clone --branch "$BRANCH" "$REPO_URL" "$APP_DIR"
cd "$APP_DIR"

python3.12 -m venv .venv
.venv/bin/pip install --upgrade pip
.venv/bin/pip install -r requirements.txt
.venv/bin/pip install -e .

# --- Configuration ----------------------------------------------------------
# prod.env has the region and table names only. With no endpoint and no keys,
# boto3 calls Amazon DynamoDB using the instance's role.
cp config/prod.env .env

# Everything above ran as root; the service runs as ec2-user.
chown -R "$APP_USER:$APP_USER" "$APP_DIR"

# --- Service ----------------------------------------------------------------
cp deploy/volunteer-signup.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now volunteer-signup.service

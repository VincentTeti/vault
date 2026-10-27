#!/usr/bin/env bash
# shellcheck shell=bash

value=$(aws iam get-account-summary --query 'SummaryMap.AccountMFAEnabled' --output text 2>&1)
rc=$?

if (( rc != 0 )); then
  echo "could not read account summary: $(first_line "$value")"
  exit 3
fi

case $value in
  1) echo "root account has MFA enabled"; exit 0 ;;
  0) echo "root account has NO MFA. Fix: sign in as root, Security credentials, Assign MFA device"; exit 2 ;;
  *) echo "unexpected value from AWS: $value"; exit 3 ;;
esac

#!/usr/bin/env bash
# shellcheck shell=bash

out=$(aws iam get-account-password-policy --query 'PasswordPolicy.MinimumPasswordLength' --output text 2>&1)
rc=$?

if (( rc != 0 )); then
  if [[ $out == *NoSuchEntity* ]]; then
    echo "no custom password policy is set. Fix: IAM, Account settings, Edit password policy"
    exit 1
  fi
  echo "could not read password policy: $(first_line "$out")"
  exit 3
fi

if [[ ! $out =~ ^[0-9]+$ ]]; then
  echo "unexpected value from AWS: $out"
  exit 3
fi

min=${MIN_PASSWORD_LENGTH:-12}
if (( out < min )); then
  echo "minimum password length is $out, should be at least $min"
  exit 1
fi
echo "password policy requires at least $out characters"
exit 0

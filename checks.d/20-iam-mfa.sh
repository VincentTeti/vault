#!/usr/bin/env bash
# shellcheck shell=bash
# shellcheck source=lib/iam.sh
source "$VAULT_DIR/lib/iam.sh"

report=$(credential_report 2>&1)
rc=$?
if (( rc != 0 )); then
  echo "could not get credential report: $(first_line "$report")"
  exit 3
fi

# One line per console user: name,mfa_active
console=$(printf '%s\n' "$report" | awk -F, '
  NR == 1 { for (i = 1; i <= NF; i++) col[$i] = i; next }
  $col["user"] != "<root_account>" && $col["password_enabled"] == "true" {
    print $col["user"] "," $col["mfa_active"]
  }')

total=0
missing=()
while IFS=, read -r user mfa; do
  [[ -n $user ]] || continue
  total=$((total + 1))
  [[ $mfa == true ]] || missing+=("$user")
done <<< "$console"

if (( total == 0 )); then
  echo "no IAM users with console access"
  exit 0
fi
if (( ${#missing[@]} > 0 )); then
  echo "${#missing[@]} of $total console users without MFA: ${missing[*]}. Fix: IAM, Users, Security credentials, Assign MFA device"
  exit 1
fi
echo "all $total console users have MFA"
exit 0

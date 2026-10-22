# shellcheck shell=bash

# Prints the IAM credential report (CSV) to stdout.
# On failure prints the error to stderr and returns 1.
credential_report() {
  local state content
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    state=$(aws iam generate-credential-report --query State --output text 2>&1) \
      || { echo "$state" >&2; return 1; }
    [[ $state == COMPLETE ]] && break
    sleep 2
  done
  [[ $state == COMPLETE ]] || { echo "credential report not ready" >&2; return 1; }
  content=$(aws iam get-credential-report --query Content --output text 2>&1) \
    || { echo "$content" >&2; return 1; }
  printf '%s' "$content" | base64 -d
}

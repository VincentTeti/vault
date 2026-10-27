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

# One line per active key: user,key_number,last_rotated,last_used
keys=$(printf '%s\n' "$report" | awk -F, '
  NR == 1 { for (i = 1; i <= NF; i++) col[$i] = i; next }
  {
    for (k = 1; k <= 2; k++) {
      if ($col["access_key_" k "_active"] == "true")
        print $col["user"] "," k "," $col["access_key_" k "_last_rotated"] "," $col["access_key_" k "_last_used_date"]
    }
  }')

now=$(date +%s)
max=${KEY_MAX_AGE_DAYS:-90}
old=() unused=() rootkey=0 total=0

while IFS=, read -r user k rotated used; do
  [[ -n $user ]] || continue
  total=$((total + 1))
  if [[ $user == "<root_account>" ]]; then rootkey=1; continue; fi
  if ! ts=$(date -d "$rotated" +%s 2>/dev/null); then continue; fi
  age=$(( (now - ts) / 86400 ))
  if (( age > max )); then old+=("$user/key$k(${age}d)"); fi
  if [[ $used == "N/A" ]] && (( age > 7 )); then unused+=("$user/key$k"); fi
done <<< "$keys"

if (( rootkey )); then
  echo "root account has an active access key. Fix: delete it under Security credentials"
  exit 2
fi
if (( ${#old[@]} + ${#unused[@]} > 0 )); then
  msg=""
  if (( ${#old[@]} )); then msg+="older than ${max} days: ${old[*]}. "; fi
  if (( ${#unused[@]} )); then msg+="never used: ${unused[*]}. "; fi
  echo "${msg}Fix: rotate or delete these keys"
  exit 1
fi
echo "$total active access key(s), none older than $max days"
exit 0

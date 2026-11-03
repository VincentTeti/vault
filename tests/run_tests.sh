#!/usr/bin/env bash
# Vault test suite. Uses a fake "aws"; never talks to AWS.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tests/fixtures.sh
source "$ROOT/tests/fixtures.sh"

PASS=0
FAIL=0
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

CHECKS=(10-root-mfa 20-iam-mfa 30-access-keys 40-password-policy 50-s3-public 60-open-ports 70-cloudtrail)

assert_eq() {   # name expected actual
  if [[ $2 == "$3" ]]; then
    PASS=$((PASS + 1))
    echo "ok   - $1"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL - $1 (expected '$2', got '$3')"
  fi
}

assert_contains() {   # name needle haystack
  if [[ $3 == *"$2"* ]]; then
    PASS=$((PASS + 1))
    echo "ok   - $1"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL - $1 (did not find '$2' in '$3')"
  fi
}

# A private config, so tests never depend on your real vault.conf
cat > "$TMP/vault.conf" <<CONF
AWS_PROFILE="test"
AWS_REGION="eu-west-1"
CHECK_TIMEOUT=30
KEY_MAX_AGE_DAYS=90
CONF

# run_vault SCENARIO NAME [ARGS...]
# Output goes to $TMP/out-NAME.txt, the exit code to $TMP/code-NAME.txt
run_vault() {
  local scenario=$1 name=$2
  shift 2
  if [[ ! -d $TMP/fx-$scenario ]]; then "make_$scenario" "$TMP/fx-$scenario"; fi
  FIXTURE_DIR="$TMP/fx-$scenario" PATH="$ROOT/tests/fakebin:$PATH" \
    VAULT_CONF="${TEST_CONF:-$TMP/vault.conf}" REPORT_DIR="$TMP/report-$name" \
    "$ROOT/vault.sh" "$@" > "$TMP/out-$name.txt" 2> "$TMP/err-$name.txt"
  echo $? > "$TMP/code-$name.txt"
}
status_of() { awk -v n="$2" '$1 == n { print $2 }' "$TMP/out-$1.txt"; }
message_of() { awk -v n="$2" '$1 == n { $1 = ""; $2 = ""; sub(/^ +/, ""); print }' "$TMP/out-$1.txt"; }
code_of() { cat "$TMP/code-$1.txt"; }

# expect_statuses NAME "STATUS STATUS ..."  (one per check, in order)
expect_statuses() {
  local name=$1 i
  local -a want
  read -r -a want <<< "$2"
  for i in "${!CHECKS[@]}"; do
    assert_eq "$name: ${CHECKS[i]} is ${want[i]}" "${want[i]}" "$(status_of "$name" "${CHECKS[i]}")"
  done
}

echo "== safety =="
resolved=$(PATH="$ROOT/tests/fakebin:$PATH" command -v aws)
assert_eq "tests use the fake aws" "$ROOT/tests/fakebin/aws" "$resolved"

echo "== good account =="
run_vault good good
assert_eq "good: exit code" 0 "$(code_of good)"
expect_statuses good "OK OK OK OK OK OK OK"

echo "== bad account =="
run_vault bad bad
assert_eq "bad: exit code" 2 "$(code_of bad)"
expect_statuses bad "CRITICAL WARNING CRITICAL WARNING CRITICAL CRITICAL CRITICAL"
assert_contains "bad: public bucket is named" "public-bucket" "$(message_of bad 50-s3-public)"
assert_contains "bad: both open groups found" "2 security group" "$(message_of bad 60-open-ports)"
assert_contains "bad: root access key is reported" "root account has an active access key" "$(message_of bad 30-access-keys)"

echo "== warning account =="
run_vault warn warn
assert_eq "warn: exit code" 1 "$(code_of warn)"
expect_statuses warn "OK WARNING WARNING WARNING WARNING OK WARNING"
assert_contains "warn: user without MFA is named" "nomfa-user" "$(message_of warn 20-iam-mfa)"
assert_contains "warn: old key is named" "old-key-user" "$(message_of warn 30-access-keys)"
assert_contains "warn: unused key is named" "unused-key-user" "$(message_of warn 30-access-keys)"
assert_contains "warn: single-region trail is named" "one-region-trail" "$(message_of warn 70-cloudtrail)"

echo "== reports (from the bad account) =="
R="$TMP/report-bad"
assert_eq "json report is valid JSON" 0 "$(jq -e . "$R/latest.json" > /dev/null 2>&1; echo $?)"
assert_eq "json overall is CRITICAL" CRITICAL "$(jq -r .overall "$R/latest.json")"
assert_eq "json counts CRITICAL" 5 "$(jq -r .summary.CRITICAL "$R/latest.json")"
assert_eq "json counts WARNING" 2 "$(jq -r .summary.WARNING "$R/latest.json")"
assert_eq "json lists all 7 checks" 7 "$(jq -r '.findings | length' "$R/latest.json")"
assert_eq "json puts the worst first" CRITICAL "$(jq -r '.findings[0].status' "$R/latest.json")"
assert_eq "json puts the mildest last" WARNING "$(jq -r '.findings[-1].status' "$R/latest.json")"
assert_eq "json has fix advice" true "$(jq -r '.findings[0].fix | length > 0' "$R/latest.json")"
assert_eq "markdown has 5 CRITICAL sections" 5 "$(grep -c '^### CRITICAL' "$R/latest.md")"
assert_contains "markdown has the overall line" "**Overall: CRITICAL**" "$(cat "$R/latest.md")"
assert_eq "report files are private" 600 "$(stat -c %a "$R/latest.json")"

echo "== partial run =="
run_vault good partial 70
assert_eq "partial run: only one check ran" 1 "$(grep -c '^[0-9][0-9]-' "$TMP/out-partial.txt")"
assert_eq "partial run: no report written" no "$([[ -e $TMP/report-partial/latest.md ]] && echo yes || echo no)"


echo "== empty account (nothing to inspect) =="
run_vault empty empty
assert_eq "empty: exit code" 2 "$(code_of empty)"
expect_statuses empty "OK OK OK OK OK OK CRITICAL"
assert_contains "empty: no users is explained" "no IAM users with console access" "$(message_of empty 20-iam-mfa)"
assert_contains "empty: missing trail is reported" "no CloudTrail trail" "$(message_of empty 70-cloudtrail)"

echo "== no regions returned (must not be a false OK) =="
run_vault noregions noregions
assert_eq "noregions: exit code" 3 "$(code_of noregions)"
expect_statuses noregions "OK OK OK OK OK UNKNOWN OK"

echo "== AccessDenied everywhere (must never look fine) =="
run_vault denied denied
assert_eq "denied: exit code" 3 "$(code_of denied)"
expect_statuses denied "UNKNOWN UNKNOWN UNKNOWN UNKNOWN UNKNOWN UNKNOWN UNKNOWN"
assert_contains "denied: the real error is shown" "AccessDenied" "$(message_of denied 50-s3-public)"

echo "== unexpected answers from AWS =="
run_vault weird weird
assert_eq "weird: exit code" 3 "$(code_of weird)"
expect_statuses weird "UNKNOWN OK OK UNKNOWN OK OK OK"

echo "== misbehaving checks =="
mkdir -p "$TMP/badchecks"
printf '#!/usr/bin/env bash\necho boom >&2\nexit 0\n' > "$TMP/badchecks/10-silent.sh"
printf '#!/usr/bin/env bash\nexit 9\n' > "$TMP/badchecks/20-crash.sh"
printf '#!/usr/bin/env bash\nexec sleep 60\n' > "$TMP/badchecks/30-hang.sh"
printf '#!/usr/bin/env bash\necho "line one"\necho "line two"\nexit 1\n' > "$TMP/badchecks/40-multiline.sh"
printf '#!/usr/bin/env bash\necho fine\nexit 0\n' > "$TMP/badchecks/50-ok.sh"
printf '#!/usr/bin/env bash\necho hidden\nexit 0\n' > "$TMP/badchecks/70-noexec.sh"
chmod +x "$TMP"/badchecks/[1-5]*.sh
printf 'AWS_PROFILE="test"\nAWS_REGION="eu-west-1"\nCHECK_TIMEOUT=2\nKEY_MAX_AGE_DAYS=90\n' > "$TMP/fast.conf"
export CHECKS_DIR="$TMP/badchecks" TEST_CONF="$TMP/fast.conf"
run_vault good badchecks
unset CHECKS_DIR TEST_CONF
assert_eq "badchecks: exit code" 3 "$(code_of badchecks)"
assert_eq "badchecks: silent check is UNKNOWN" UNKNOWN "$(status_of badchecks 10-silent)"
assert_contains "badchecks: silent check is explained" "printed nothing" "$(message_of badchecks 10-silent)"
assert_eq "badchecks: crashing check is UNKNOWN" UNKNOWN "$(status_of badchecks 20-crash)"
assert_contains "badchecks: crash exit code is shown" "exit 9" "$(message_of badchecks 20-crash)"
assert_eq "badchecks: hanging check is UNKNOWN" UNKNOWN "$(status_of badchecks 30-hang)"
assert_contains "badchecks: the timeout is reported" "timed out" "$(message_of badchecks 30-hang)"
assert_eq "badchecks: multi-line output keeps the first line" "WARNING line one" "$(status_of badchecks 40-multiline) $(message_of badchecks 40-multiline)"
assert_eq "badchecks: a good check next to bad ones is OK" OK "$(status_of badchecks 50-ok)"
assert_eq "badchecks: a non-executable file is ignored" "" "$(status_of badchecks 70-noexec)"
assert_contains "badchecks: stderr of a check is kept" "boom" "$(cat "$TMP/report-badchecks/errors/10-silent.err")"
assert_contains "badchecks: the user is told about check errors" "some checks wrote error output" "$(cat "$TMP/err-badchecks.txt")"

echo
echo "$PASS passed, $FAIL failed"
exit $(( FAIL > 0 ))

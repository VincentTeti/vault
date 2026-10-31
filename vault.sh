#!/usr/bin/env bash
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=lib/report.sh
source "$SCRIPT_DIR/lib/report.sh"

load_config "${VAULT_CONF:-$SCRIPT_DIR/vault.conf}"
CHECKS_DIR="${CHECKS_DIR:-$SCRIPT_DIR/checks.d}"
REPORT_DIR="${REPORT_DIR:-$SCRIPT_DIR/reports}"
ERR_DIR="$REPORT_DIR/errors"
mkdir -p "$ERR_DIR"
rm -f "$ERR_DIR"/*.err

# Use only the vault profile, never keys that happen to be in the environment
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
export AWS_PROFILE AWS_DEFAULT_REGION="$AWS_REGION" AWS_DEFAULT_OUTPUT=json AWS_PAGER=""
export KEY_MAX_AGE_DAYS
export VAULT_DIR="$SCRIPT_DIR"
export -f first_line

declare -a ORDER=()
declare -A STATUS=() MESSAGE=()
worst=0

for check in "$CHECKS_DIR"/*.sh; do
  [[ -x $check ]] || continue
  name=$(basename "$check" .sh)
  if [[ -n ${1:-} && $name != *"$1"* ]]; then continue; fi

  out=$(timeout -k 2 "$CHECK_TIMEOUT" "$check" 2>"$ERR_DIR/$name.err")
  code=$?

  if (( code > 3 )); then
    out="check crashed or timed out (exit $code)"
    code=3
  elif [[ -z $out ]]; then
    out="check printed nothing"
    code=3
  fi
  out=${out%%$'\n'*}

  ORDER+=("$name")
  STATUS[$name]=$code
  MESSAGE[$name]=$out
  if (( $(rank "$code") > $(rank "$worst") )); then worst=$code; fi
done

(( ${#ORDER[@]} > 0 )) || die "no executable checks found in $CHECKS_DIR"

printf '%-22s %-9s %s\n' CHECK STATUS MESSAGE
for name in "${ORDER[@]}"; do
  printf '%-22s %-9s %s\n' "$name" "$(status_word "${STATUS[$name]}")" "${MESSAGE[$name]}"
done

# Only a full run writes a report; a partial run (./vault.sh 70) would mislead
if [[ -z ${1:-} ]]; then
  if write_reports "$REPORT_DIR" "$worst"; then
    echo "report: $REPORT_DIR/latest.md" >&2
  else
    log "WARNING: could not write the report"
  fi
fi

if [[ -n $(find "$ERR_DIR" -name '*.err' -size +0 -print -quit) ]]; then
  echo "note: some checks wrote error output, see $ERR_DIR" >&2
fi

exit "$worst"

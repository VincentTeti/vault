# shellcheck shell=bash
# shellcheck disable=SC2154,SC2153
# Report helpers. They use ORDER, STATUS and MESSAGE, which vault.sh sets.

# Split "message text. Fix: advice" into REPORT_MSG and REPORT_FIX
split_message() {
  local m=${1//$'\t'/ }
  if [[ $m == *" Fix: "* ]]; then
    REPORT_FIX=${m#* Fix: }
    REPORT_MSG=${m%% Fix: *}
  else
    REPORT_FIX=""
    REPORT_MSG=$m
  fi
}

# Check names, most severe first
sorted_checks() {
  local name
  for name in "${ORDER[@]}"; do
    printf '%s %s\n' "$(rank "${STATUS[$name]}")" "$name"
  done | sort -k1,1nr -k2,2 | cut -d' ' -f2
}

# How many checks have the status word given in $1
count_of() {
  local name n=0
  for name in "${ORDER[@]}"; do
    if [[ $(status_word "${STATUS[$name]}") == "$1" ]]; then n=$((n + 1)); fi
  done
  echo "$n"
}

# write_json OUTPUT_FILE WORST_CODE
write_json() {
  local out=$1 worst=$2 tmp name
  tmp=$(mktemp "$out.XXXXXX") || return 1
  while read -r name; do
    split_message "${MESSAGE[$name]}"
    printf '%s\t%s\t%s\t%s\n' "$name" "$(status_word "${STATUS[$name]}")" "$REPORT_MSG" "$REPORT_FIX"
  done < <(sorted_checks) |
    jq -Rn --arg generated "$(date -Iseconds)" --arg overall "$(status_word "$worst")" '
      [inputs | select(length > 0) | split("\t")
        | {check: .[0], status: .[1], message: .[2], fix: .[3]}] as $f
      | def n($s): $f | map(select(.status == $s)) | length;
      {generated: $generated,
       overall: $overall,
       summary: {OK: n("OK"), WARNING: n("WARNING"), CRITICAL: n("CRITICAL"), UNKNOWN: n("UNKNOWN")},
       findings: $f}' > "$tmp" || { rm -f "$tmp"; return 1; }
  chmod 600 "$tmp"
  mv "$tmp" "$out"
}

# write_markdown OUTPUT_FILE WORST_CODE
write_markdown() {
  local out=$1 worst=$2 tmp name status
  tmp=$(mktemp "$out.XXXXXX") || return 1
  {
    printf '# Vault report\n\n'
    printf 'Generated: %s\n\n' "$(date '+%F %T %Z')"
    printf '**Overall: %s**\n\n' "$(status_word "$worst")"
    printf '| Status | Count |\n|---|---|\n'
    for status in CRITICAL UNKNOWN WARNING OK; do
      printf '| %s | %s |\n' "$status" "$(count_of "$status")"
    done
    printf '\n## Findings\n'
    while read -r name; do
      split_message "${MESSAGE[$name]}"
      printf '\n### %s: %s\n\n%s\n' "$(status_word "${STATUS[$name]}")" "$name" "$REPORT_MSG"
      if [[ -n $REPORT_FIX ]]; then
        printf '\n**Fix:** %s\n' "$REPORT_FIX"
      fi
    done < <(sorted_checks)
  } > "$tmp"
  chmod 600 "$tmp"
  mv "$tmp" "$out"
}

# write_reports REPORT_DIR WORST_CODE
write_reports() {
  local dir=$1 worst=$2 stamp
  stamp=$(date '+%Y%m%d-%H%M%S')
  mkdir -p "$dir"
  chmod 700 "$dir"
  write_markdown "$dir/report-$stamp.md" "$worst" || return 1
  write_json "$dir/report-$stamp.json" "$worst" || return 1
  cp -p "$dir/report-$stamp.md" "$dir/latest.md"
  cp -p "$dir/report-$stamp.json" "$dir/latest.json"
}

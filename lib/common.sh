# shellcheck shell=bash

log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >&2; }
die() { log "ERROR: $*"; exit 1; }

load_config() {
  local conf=$1 var
  [[ -r $conf ]] || die "config file not readable: $conf"
  # shellcheck source=/dev/null
  source "$conf"
  for var in AWS_PROFILE AWS_REGION CHECK_TIMEOUT KEY_MAX_AGE_DAYS; do
    [[ -n ${!var:-} ]] || die "missing setting in $conf: $var"
  done
}

status_word() {
  case $1 in
    0) echo OK ;;
    1) echo WARNING ;;
    2) echo CRITICAL ;;
    *) echo UNKNOWN ;;
  esac
}

# Severity order: OK < WARNING < UNKNOWN < CRITICAL
rank() {
  case $1 in
    0) echo 0 ;;
    1) echo 1 ;;
    3) echo 2 ;;
    *) echo 3 ;;
  esac
}

# First non-blank line of a text (AWS errors often start with a blank line)
first_line() { printf '%s\n' "$1" | sed -n '/[^[:space:]]/{p;q}'; }

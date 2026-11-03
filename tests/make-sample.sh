#!/usr/bin/env bash
# Builds docs/sample-* from the fake aws. No real AWS access, no real data.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=tests/fixtures.sh
source "$ROOT/tests/fixtures.sh"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/fx"
make_bad "$TMP/fx"
printf 'AWS_PROFILE="sample"\nAWS_REGION="eu-west-1"\nCHECK_TIMEOUT=30\nKEY_MAX_AGE_DAYS=90\n' > "$TMP/vault.conf"

PATH="$ROOT/tests/fakebin:$PATH" FIXTURE_DIR="$TMP/fx" VAULT_CONF="$TMP/vault.conf" \
  REPORT_DIR="$TMP/reports" "$ROOT/vault.sh" > "$TMP/table.txt" 2>/dev/null

mkdir -p "$ROOT/docs"
cp "$TMP/table.txt" "$ROOT/docs/sample-output.txt"
for ext in md json; do
  f=$(ls -t "$TMP"/reports/report-*."$ext" 2>/dev/null | head -1)
  [ -n "$f" ] && cp "$f" "$ROOT/docs/sample-report.$ext"
done
echo "wrote docs/sample-output.txt, docs/sample-report.md, docs/sample-report.json"

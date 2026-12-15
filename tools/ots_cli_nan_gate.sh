#!/bin/sh
# ots_cli_nan_gate.sh - hex master/root -> hex sig/pub/kid in one guest.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/ots_cli.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "ots_cli_nan: FAIL ($*)" >&2; exit 1; }
IMG=${OTS_CLI_NAN:-src/nan/ots_cli_test.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
timeout 300 ./aarch64/android/nan_cli --img "$IMG" --mem 64 \
  --steps 500000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "hex output mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "ots_cli_nan: PASS (hex master/root -> 4288-char sig + pub + kid; ${steps:-})"

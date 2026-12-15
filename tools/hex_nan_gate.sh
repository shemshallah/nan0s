#!/bin/sh
# hex_nan_gate.sh - NaN hex text <-> byte codec round trip.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/hex_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "hex_nan: FAIL ($*)" >&2; exit 1; }
IMG=${HEX_NAN:-src/nan/hex_test.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
timeout 60 ./aarch64/android/nan_cli --img "$IMG" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "round-trip mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "hex_nan: PASS (parse + emit round trip; ${steps:-})"

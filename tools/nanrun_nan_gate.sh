#!/bin/sh
# nanrun_nan_gate.sh - .nan text -> canonical words, executed by n16i.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nanrun.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail(){ echo "nanrun: FAIL ($*)" >&2; exit 1; }
IMG=${NANRUN_NAN:-src/nan/nanrun_test.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing nan_cli"
timeout 60 ./aarch64/android/nan_cli --img "$IMG" --mem 16 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'HI' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "word load or n16i run"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "nanrun: PASS (.nan text -> canonical words -> n16i prints HI; ${steps:-})"

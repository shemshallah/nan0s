#!/bin/sh
# nbundle_gate.sh - NaN-native nhost bundle writer.
#
# nbundle_test.nan walks the nawk include graph; nbundle_norm.nan covers
# './a.nas', 'sub/../a.nas' and duplicate includes.  Both compare every
# output character with an embedded host reference.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nbundle.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nbundle: FAIL ($*)" >&2; exit 1; }
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
run() {
  img=$1; label=$2
  [ -f "$img" ] || fail "missing $img"
  timeout 120 ./aarch64/android/nan_cli --img "$img" --mem 64 \
    --steps 50000000 --serial > "$T/out" 2> "$T/err" || true
  grep -qx 'P' "$T/out" || {
    echo '--- serial ---' >&2; cat -v "$T/out" >&2
    tail -2 "$T/err" >&2; fail "$label"; }
  steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
  echo "nbundle: PASS ($label; ${steps:-})"
}
run src/nan/nbundle_test.nan "nawk graph, 29453 chars"
run src/nan/nbundle_norm.nan "normalize + dedup, 268 chars"

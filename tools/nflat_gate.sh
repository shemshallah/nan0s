#!/bin/sh
# nflat_gate.sh - NaN-native .include flattener vs embedded host references.
#
# Both fixtures embed the source files and the expected flat text; the
# checked-in .nan artifacts run the flattener and compare every character.
# No gawk, nmk.awk, dd, or cmp is used at gate time.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nflat.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nflat: FAIL ($*)" >&2; exit 1; }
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
  echo "nflat: PASS ($label; ${steps:-})"
}
run src/nan/nflat_test.nan "nawk include graph, 23874 chars"
run src/nan/nflat_nested.nan "nested + CRLF + quote edges, 164 chars"

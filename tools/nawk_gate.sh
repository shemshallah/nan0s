#!/bin/sh
# nawk_gate.sh - NaN-native pattern/action engine fixtures.
#   sum $2 over 3 records -> 120
#   /error/ count         -> 2
#   a[$1] += $2; print a[10] -> 4
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nawk.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nawk: FAIL ($*)" >&2; exit 1; }
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
awk -f tools/nmk.awk -v CMD=emit src/tests/nawk_test.nas \
  > "$T/t.nan" 2> "$T/emit.e" || { cat "$T/emit.e" >&2; fail emit; }
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 256 \
  --steps 200000000 --serial > "$T/out" 2> "$T/err" || true
printf '120\n2\n4\n2\nerror\n123\n60\n3\n12\n287454020\n1144201745\n9\n10\n1\n2\n3\n4660\n0\n2\nO\n' > "$T/expected"
cmp -s "$T/expected" "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "output mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "nawk: PASS (sum, literal, table, NFA, captures, text, emit, args, endian, math, block, mem, lines; ${steps:-})"

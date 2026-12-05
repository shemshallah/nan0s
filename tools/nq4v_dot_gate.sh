#!/bin/sh
# nq4v_dot_gate.sh - pure-NaN Q4xQ8 VDP4B4 dot correctness.
# 128 Q4 weights (all 1) x 128 Q8 activations (all 127), per-block scale 1/127
# -> exactly 128.0.  No C in the product path.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nq4v_dot.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nq4v_dot: FAIL ($*)" >&2; exit 1; }

awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nq4v_dot_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"
awk -f tools/nmk.awk -v CMD=check "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"
for sym in nq4v_dot128 VDP4B4 VLOAD VGET CVTIF; do
  grep -q "^$sym " "$T/labels" && continue
  grep -q "$sym" "$T/t.nan" || fail "missing $sym"
done
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 16 \
  --steps 1000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "vector dot did not prove O"; }
printf 'O\n'
echo "nq4v_dot: PASS (128 Q4xQ8 weights, VDP4B4, per-block scale, exact 128.0)"
sed -n 's/.*steps, rc=.*/&/p' "$T/err" | tail -1

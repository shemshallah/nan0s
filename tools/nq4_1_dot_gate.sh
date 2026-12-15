#!/bin/sh
# nq4_1_dot_gate.sh - expanded Q4_1 dot and 2-row GEMV.
#
# Builds src/tests/nq4_1_dot_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links the real src/lib/nq4.nas.
#
# Proves: y = d*q + m over all 32 weights, accumulation in i=0..31 order,
# all-ones dot = 448.0 and first-half-ones dot = 224.0, plus a 2-row GEMV
# over two 6-word blocks with exact 448/448 output.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nq4_1_dot.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nq4_1_dot: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nq4.nas ] || fail "missing src/lib/nq4.nas"
[ -f src/tests/nq4_1_dot_test.nas ] || fail "missing test image"
for sym in nq4_1_dot32 nq4_1_gemv; do
  grep -q "^$sym:" src/lib/nq4.nas || fail "missing $sym"
  grep -q "@$sym" src/tests/nq4_1_dot_test.nas || fail "test does not call $sym"
done
grep -q '0x43E00000' src/tests/nq4_1_dot_test.nas || fail "no 448.0 dot"
grep -q '0x43600000' src/tests/nq4_1_dot_test.nas || fail "no 224.0 dot"
grep -q '0xBF800000' src/tests/nq4_1_dot_test.nas || fail "no m = -1.0"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nq4_1_dot_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nq4_1_dot32 nq4_1_gemv; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "Q4_1 dot self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nq4_1_dot: PASS (Q4_1 y=d*q+m dot 448/224, 2-row GEMV 448/448)"

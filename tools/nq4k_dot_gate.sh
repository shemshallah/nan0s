#!/bin/sh
# nq4k_dot_gate.sh - Q4_K 256-weight dot and 2-row GEMV.
#
# Builds src/tests/nq4k_dot_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links the real src/lib/nq4.nas.
#
# Proves: all-ones dot = 8136.0, alternating dot = 4184.0, ramp dot = 12160.0
# over the Q4_K scalar-reference values, plus a 2-row GEMV with exact
# 8136/8136 output.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nq4k_dot.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nq4k_dot: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nq4.nas ] || fail "missing src/lib/nq4.nas"
[ -f src/tests/nq4k_dot_test.nas ] || fail "missing test image"
for sym in nq4k_dot256 nq4k_gemv; do
  grep -q "^$sym:" src/lib/nq4.nas || fail "missing $sym"
  grep -q "@$sym" src/tests/nq4k_dot_test.nas || fail "test does not call $sym"
done
grep -q '0x45FE4000' src/tests/nq4k_dot_test.nas || fail "no 8136.0 dot"
grep -q '0x4582C000' src/tests/nq4k_dot_test.nas || fail "no 4184.0 dot"
grep -q '0x463E0000' src/tests/nq4k_dot_test.nas || fail "no 12160.0 dot"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nq4k_dot_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nq4k_dot256 nq4k_gemv; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 120 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "Q4_K dot self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nq4k_dot: PASS (Q4_K dots 8136/4184/12160, 2-row GEMV 8136/8136)"

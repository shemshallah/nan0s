#!/bin/sh
# nq6k_dot_gate.sh - Q6_K dot and 2-row GEMV.
#
# Builds src/tests/nq6k_dot_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links the real src/lib/nq4.nas.
#
# Proves: all-ones dot = -1820.0, alternating dot = 764.0, ramp dot = 1104.0
# over the byte-addressed Q6_K scalar reference, plus a 2-row GEMV with
# 212-byte stride returning -1820/-1820.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nq6k_dot.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nq6k_dot: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nq4.nas ] || fail "missing src/lib/nq4.nas"
[ -f src/tests/nq6k_dot_test.nas ] || fail "missing test image"
for sym in nq6k_dot256 nq6k_gemv; do
  grep -q "^$sym:" src/lib/nq4.nas || fail "missing $sym"
  grep -q "@$sym" src/tests/nq6k_dot_test.nas || fail "test does not call $sym"
done
grep -q '0xC4E38000' src/tests/nq6k_dot_test.nas || fail "no -1820.0 dot"
grep -q '0x443F0000' src/tests/nq6k_dot_test.nas || fail "no 764.0 dot"
grep -q '0x448A0000' src/tests/nq6k_dot_test.nas || fail "no 1104.0 dot"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nq6k_dot_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nq6k_dot256 nq6k_gemv; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 120 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "Q6_K dot self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nq6k_dot: PASS (Q6_K dots -1820/764/1104, 2-row GEMV -1820/-1820)"

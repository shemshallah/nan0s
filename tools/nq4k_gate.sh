#!/bin/sh
# nq4k_gate.sh - exact Q4_K 256-weight super-block dequantization.
#
# Builds src/tests/nq4k_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links the real src/lib/nq4.nas.
#
# Proves: the llama.cpp Q4_K block layout (f16 d/dmin, 12 packed 6-bit
# scale/min bytes, 128 4-bit weight bytes) dequantizes to the scalar
# reference y = d*s*q - dmin*m for all eight sub-blocks, both the j<4 and
# j>=4 6-bit packing paths, both nibble halves, and the 256-boundary NaN.
# Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nq4k.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nq4k: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nq4.nas ] || fail "missing src/lib/nq4.nas"
[ -f src/tests/nq4k_test.nas ] || fail "missing test image"
grep -q '^nq4k_dequant:' src/lib/nq4.nas || fail "missing nq4k_dequant"
grep -q '^nq4k_byte:' src/lib/nq4.nas || fail "missing nq4k_byte"
grep -q '@nq4k_dequant' src/tests/nq4k_test.nas || fail "test does not call nq4k_dequant"
grep -q '0x38003C00' src/tests/nq4k_test.nas || fail "no f16 d/dmin block header"
grep -q '0x78675645' src/tests/nq4k_test.nas || fail "no packed 6-bit scales"
grep -q '0x7FC00000' src/tests/nq4k_test.nas || fail "no 256-boundary NaN"
grep -q '0xBF800000' src/tests/nq4k_test.nas || fail "no negative min case"
grep -q '36 words' src/tests/nq4k_test.nas || fail "no super-block layout note"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nq4k_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

grep -q '^nq4k_dequant ' "$T/labels" || fail "missing image symbol nq4k_dequant"

timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "Q4_K self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nq4k: PASS (Q4_K f16 d/dmin, 6-bit packed scales/mins, all 8 sub-blocks, both nibbles, 256-boundary NaN)"

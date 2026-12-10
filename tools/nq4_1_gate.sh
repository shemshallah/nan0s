#!/bin/sh
# nq4_1_gate.sh - exact expanded Q4_1 dequantization.
#
# Builds src/tests/nq4_1_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links the real src/lib/nq4.nas.
#
# Proves: the expanded Q4_1 block (f32 d, f32 m, 16 packed bytes) dequantizes
# as y = d*q + m for low/high nibbles, and index 32 returns NaN.  The block is
# the converted form of GGUF block_q4_1 (f16 d/m + 16 bytes); the public
# SmolLM2-135M Q4_0 GGUF uses Q4_1 for its FFN-down tensors.
# Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nq4_1.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nq4_1: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nq4.nas ] || fail "missing src/lib/nq4.nas"
[ -f src/tests/nq4_1_test.nas ] || fail "missing test image"
grep -q '^nq4_1_dequant:' src/lib/nq4.nas || fail "missing nq4_1_dequant"
grep -q '@nq4_1_dequant' src/tests/nq4_1_test.nas || fail "test does not call nq4_1_dequant"
grep -q '0xC3D2E1F0' src/tests/nq4_1_test.nas || fail "no Q4_1 payload"
grep -q '0x40000000' src/tests/nq4_1_test.nas || fail "no d = 2.0"
grep -q '0xBF800000' src/tests/nq4_1_test.nas || fail "no m = -1.0"
grep -q '0x7FC00000' src/tests/nq4_1_test.nas || fail "no 32-boundary NaN"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nq4_1_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

grep -q '^nq4_1_dequant ' "$T/labels" || fail "missing image symbol nq4_1_dequant"

timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "Q4_1 self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nq4_1: PASS (expanded Q4_1 f32 d/m, low/high nibbles, y=d*q+m, 32-boundary NaN)"

#!/bin/sh
# ngguf_q4_1_gate.sh - GGUF Q4_1 parse -> expanded block -> dot/GEMV.
#
# Builds src/tests/ngguf_q4_1_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links the real nq4.nas and
# ngguf.nas.
#
# Proves: one Q4_1 tensor parses with dtype 3/1 block/abs 64/size 20;
# ngguf_blocks_to_nq4 converts f16 d/m to f32 and copies the payload bytes;
# nq4_1_dot32 is 448.0 and a 1-row GEMV agrees.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/ngguf_q4_1.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "ngguf_q4_1: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nq4.nas ] || fail "missing src/lib/nq4.nas"
[ -f src/lib/ngguf.nas ] || fail "missing src/lib/ngguf.nas"
[ -f src/lib/nmodel_gguf.nas ] || fail "missing src/lib/nmodel_gguf.nas"
[ -f src/tests/ngguf_q4_1_test.nas ] || fail "missing test image"
grep -q '^.equ NG_DT_Q4_1' src/lib/ngguf.nas || fail "missing Q4_1 dtype"
grep -q '^.equ NG_Q4_1_BYTES' src/lib/ngguf.nas || fail "missing Q4_1 block size"
grep -q '@ngguf_blocks_to_nq4' src/tests/ngguf_q4_1_test.nas || fail "no conversion call"
grep -q '@nmod_gemv_gguf' src/tests/ngguf_q4_1_test.nas || fail "no mixed-type dispatch call"
grep -q '0xF0E1D2C3' src/tests/ngguf_q4_1_test.nas || fail "no Q4_1 payload"
grep -q '0x43E00000' src/tests/ngguf_q4_1_test.nas || fail "no 448.0 dot"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/ngguf_q4_1_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in ngguf_parse ngguf_blocks_to_nq4 nq4_1_dot32 nq4_1_gemv nmod_gemv_gguf; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "GGUF Q4_1 self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "ngguf_q4_1: PASS (parse dtype 3, f16 d/m -> f32, payload copy, dot/GEMV 448.0, nmod mixed-type dispatch 448.0)"

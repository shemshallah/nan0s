#!/bin/sh
# nmod_layer_gqa_gate.sh - multi-token GQA attention + SwiGLU MLP layer.
#
# Builds src/tests/nmod_layer_gqa_test.nas with the NaN-native assembler and runs it on
# the aarch64/android nan_cli NaN machine.
#
# Two tokens x0=2, x1=4; 3 Q / 1 KV model 96/head 32; GQA contexts 1 give
# residual 3/5; the zero MLP gate leaves 3/5.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nmod_layer_gqa.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nmod_layer_gqa: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nmod_layer_gqa.nas ] || fail "missing src/lib/nmod_layer_gqa.nas"
[ -f src/tests/nmod_layer_gqa_test.nas ] || fail "missing test image"
grep -q '^nmod_layer_gqa:' src/lib/nmod_layer_gqa.nas || fail "missing layer"
grep -q '@nmod_layer_gqa_stack' src/tests/nmod_layer_gqa_test.nas || fail "test does not call stack"
grep -q '0x3141474C' src/tests/nmod_layer_gqa_test.nas || fail "no LGA1 context"
grep -q '0x40400000' src/tests/nmod_layer_gqa_test.nas || fail "no 3.0 residual"
grep -q '0x40A00000' src/tests/nmod_layer_gqa_test.nas || fail "no 5.0 residual"
grep -q '0x40800000' src/tests/nmod_layer_gqa_test.nas || fail "no 4.0 stack residual"
grep -q '0x40C00000' src/tests/nmod_layer_gqa_test.nas || fail "no 6.0 stack residual"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nmod_layer_gqa_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nmod_layer_gqa nmod_layer_gqa_stack nmod_gqa nmod_attn nq4_gemv_n nmod_swiglu; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 240 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 256 \
  --steps 100000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "GQA layer did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nmod_layer_gqa: PASS (2 tokens, GQA+MLP x=3/5, 2-layer stack x=4/6)"

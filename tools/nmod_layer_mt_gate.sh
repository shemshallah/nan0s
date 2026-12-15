#!/bin/sh
# nmod_layer_mt_gate.sh - multi-token attention + SwiGLU MLP layer.
#
# Builds src/tests/nmod_layer_mt_test.nas with the NaN-native assembler and runs it on
# the aarch64/android nan_cli NaN machine.
#
# Two tokens x0=2, x1=4.  Attention with Wq/Wk zero and Wv/Wo identity gives
# x0=3, x1=5.  MLP gate=0 makes SwiGLU/down zero, so the final residuals stay
# 3/5.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nmod_layer_mt.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nmod_layer_mt: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nmod_layer_mt.nas ] || fail "missing src/lib/nmod_layer_mt.nas"
[ -f src/tests/nmod_layer_mt_test.nas ] || fail "missing test image"
grep -q '^nmod_layer_mt:' src/lib/nmod_layer_mt.nas || fail "missing layer"
grep -q '^nmod_layer_mt_stack:' src/lib/nmod_layer_mt.nas || fail "missing stack"
grep -q '@nmod_layer_mt_stack' src/tests/nmod_layer_mt_test.nas || fail "test does not call stack"
grep -q '0x314C4D4E' src/tests/nmod_layer_mt_test.nas || fail "no NML1 context"
grep -q '0x40400000' src/tests/nmod_layer_mt_test.nas || fail "no 3.0 residual"
grep -q '0x40A00000' src/tests/nmod_layer_mt_test.nas || fail "no 5.0 residual"
grep -q '0x40800000' src/tests/nmod_layer_mt_test.nas || fail "no 4.0 stack residual"
grep -q '0x40C00000' src/tests/nmod_layer_mt_test.nas || fail "no 6.0 stack residual"
grep -q '0x42000000' src/tests/nmod_layer_mt_test.nas || fail "no 32.0 30-layer residual"
grep -q '0x42080000' src/tests/nmod_layer_mt_test.nas || fail "no 34.0 30-layer residual"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nmod_layer_mt_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nmod_layer_mt nmod_layer_mt_stack nmod_attn_layer nmod_attn nq4_gemv_n; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 180 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 128 \
  --steps 30000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "multi-token layer did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nmod_layer_mt: PASS (1 layer x=3/5, 2-layer x=4/6, 30-layer x=32/34)"

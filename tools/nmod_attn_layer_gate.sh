#!/bin/sh
# nmod_attn_layer_gate.sh - two-token Q/K/V attention sublayer.
#
# Builds src/tests/nmod_attn_layer_test.nas with the NaN-native assembler and runs it on
# the aarch64/android nan_cli NaN machine.
#
# x0=2, x1=4; Wq/Wk zero, Wv/Wo identity.  RMSNorm is 1 for both constant
# rows, so the causal contexts are 1.0 and (1+1)/2 = 1.0; residual x0=3,
# x1=5.  Proves per-token RMSNorm, Q/K/V projections, nmod_attn, Wo and
# residual.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nmod_attn_layer.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nmod_attn_layer: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nmod_attn_layer.nas ] || fail "missing src/lib/nmod_attn_layer.nas"
[ -f src/tests/nmod_attn_layer_test.nas ] || fail "missing test image"
grep -q '^nmod_attn_layer:' src/lib/nmod_attn_layer.nas || fail "missing layer"
grep -q '^nmod_attn:' src/lib/nmod_attn.nas || fail "missing nmod_attn"
grep -q '@nmod_attn_layer' src/tests/nmod_attn_layer_test.nas || fail "test does not call layer"
grep -q '0x314C414E' src/tests/nmod_attn_layer_test.nas || fail "no NAL1 context"
grep -q '0x40400000' src/tests/nmod_attn_layer_test.nas || fail "no 3.0 residual"
grep -q '0x40A00000' src/tests/nmod_attn_layer_test.nas || fail "no 5.0 residual"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nmod_attn_layer_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nmod_attn_layer nmod_attn nq4_gemv_n; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 120 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 128 \
  --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "attention sublayer did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nmod_attn_layer: PASS (2 tokens, per-token RMSNorm/Q/K/V, causal attn, Wo, residual x=3/5)"

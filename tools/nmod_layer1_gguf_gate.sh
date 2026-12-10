#!/bin/sh
# nmod_layer1_gguf_gate.sh - first layer over parsed GGUF tensor records.
#
# Builds src/tests/nmod_layer1_gguf_test.nas with the NaN-native assembler and runs it on
# the aarch64/android nan_cli NaN machine.
#
# Five Q4_0 [32,32] tensors: V/Wo/up/down identity, gate zero.  x=2.0 ->
# RMSNorm 1 -> V/Wo 1 -> residual 3; norm2=1; gate=0/up=1 -> SwiGLU 0; down 0;
# residual 3.  Proves the layer runs entirely through parsed GGUF records and
# nmod_gemv_gguf_tensor.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nmod_layer1_gguf.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nmod_layer1_gguf: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nmodel_layer_gguf.nas ] || fail "missing src/lib/nmodel_layer_gguf.nas"
[ -f src/tests/nmod_layer1_gguf_test.nas ] || fail "missing test image"
grep -q '^nmod_layer1_gguf:' src/lib/nmodel_layer_gguf.nas || fail "missing layer"
grep -q '@nmod_layer1_gguf' src/tests/nmod_layer1_gguf_test.nas || fail "test does not call layer"
grep -q '0x324C594E' src/tests/nmod_layer1_gguf_test.nas || fail "no NLY2 context"
grep -q '0x40400000' src/tests/nmod_layer1_gguf_test.nas || fail "no 3.0 expected"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nmod_layer1_gguf_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in ngguf_parse nmod_gemv_gguf_tensor nmod_layer1_gguf; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 180 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 128 \
  --steps 30000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "GGUF layer self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nmod_layer1_gguf: PASS (5 parsed Q4_0 tensors, RMSNorm/attention/MLP/residual -> x=3.0)"

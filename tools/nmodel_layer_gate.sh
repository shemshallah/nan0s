#!/bin/sh
# nmodel_layer_gate.sh - layer primitives: add, scale, SiLU, SwiGLU.
#
# Builds src/tests/nmodel_layer_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links the real src/lib/nmodel.nas.
#
# Proves: dst [1,2,3] + src [0.5,0.25,0] = [1.5,2.25,3.0]; scale by 2 gives
# [3.0,4.5,6.0]; SiLU(0)=0; zero-gate and zero-up SwiGLU are zero.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nmodel_layer.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nmodel_layer: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nmodel.nas ] || fail "missing src/lib/nmodel.nas"
[ -f src/tests/nmodel_layer_test.nas ] || fail "missing test image"
for sym in nmod_add nmod_scale nmod_silu nmod_swiglu; do
  grep -q "^$sym:" src/lib/nmodel.nas || fail "missing $sym"
  grep -q "@$sym" src/tests/nmodel_layer_test.nas || fail "test does not call $sym"
done
grep -q '0x3FC00000' src/tests/nmodel_layer_test.nas || fail "no 1.5 add"
grep -q '0x40900000' src/tests/nmodel_layer_test.nas || fail "no 4.5 scale"
grep -q '0x40C00000' src/tests/nmodel_layer_test.nas || fail "no 6.0 scale"
grep -q '0x3F3B26A8' src/tests/nmodel_layer_test.nas || fail "no SiLU(1)"
grep -q '0xBE89B2B1' src/tests/nmodel_layer_test.nas || fail "no SiLU(-1)"
grep -q '0x3FBB26A8' src/tests/nmodel_layer_test.nas || fail "no SwiGLU(1,2)"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nmodel_layer_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nmod_add nmod_scale nmod_silu nmod_swiglu; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "layer primitive self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nmodel_layer: PASS (add/scale exact, SiLU 0/1/-1, SwiGLU zero and (1,2))"

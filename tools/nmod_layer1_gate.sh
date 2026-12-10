#!/bin/sh
# nmod_layer1_gate.sh - first composed transformer layer (one token, one head).
#
# Builds src/tests/nmod_layer1_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.
#
# Proves: x=2, RMSNorm=1, V/Wo identity -> attention context 1, residual 3,
# norm2=1, gate=0/up=1 -> SwiGLU=0, down=0, residual remains 3.0 for all 32
# elements.  This is the first full RMSNorm->attention->residual->RMSNorm->
# SwiGLU->residual composition; multi-token/GQA remains open.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nmod_layer1.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nmod_layer1: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nmodel_layer.nas ] || fail "missing src/lib/nmodel_layer.nas"
grep -q '^nmod_stack:' src/lib/nmodel_layer.nas || fail "missing nmod_stack"
[ -f src/tests/nmod_layer1_test.nas ] || fail "missing test image"
grep -q '^nmod_layer1:' src/lib/nmodel_layer.nas || fail "missing nmod_layer1"
grep -q '@nmod_stack' src/tests/nmod_layer1_test.nas || fail "test does not call nmod_stack"
grep -q '0x31594C4E' src/tests/nmod_layer1_test.nas || fail "no NLY1 context"
grep -q '0x40400000' src/tests/nmod_layer1_test.nas || fail "no 3.0 expected"
grep -q '0x40800000' src/tests/nmod_layer1_test.nas || fail "no 4.0 expected"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nmod_layer1_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nmod_layer1 nmod_stack; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 120 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "layer composition did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nmod_layer1: PASS (1 layer x=3.0; 2-layer stack x=4.0)"

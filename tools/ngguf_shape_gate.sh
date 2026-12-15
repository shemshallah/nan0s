#!/bin/sh
# ngguf_shape_gate.sh - shape-derived multi-block GEMV.
#
# Builds src/tests/ngguf_shape_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links ngguf.nas, nq4.nas and
# nmodel_gguf.nas.
#
# Proves: a Q4_1 tensor [64,2] (two 32-weight blocks per row, two rows)
# parses with 4 blocks/abs 96/size 80, and nmod_gemv_gguf_tensor derives
# bpr=2/rows=2 and returns 896/896.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/ngguf_shape.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "ngguf_shape: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nmodel_gguf.nas ] || fail "missing src/lib/nmodel_gguf.nas"
[ -f src/tests/ngguf_shape_test.nas ] || fail "missing test image"
grep -q '^nmod_gemv_gguf_tensor:' src/lib/nmodel_gguf.nas || fail "missing tensor helper"
grep -q '@nmod_gemv_gguf_tensor' src/tests/ngguf_shape_test.nas || fail "test does not call helper"
grep -q '0x44600000' src/tests/ngguf_shape_test.nas || fail "no 896.0 expected"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/ngguf_shape_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in ngguf_parse nmod_gemv_gguf_n nmod_gemv_gguf_tensor; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 120 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "shape-derived GEMV self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "ngguf_shape: PASS (Q4_1 [64,2], derived bpr=2/rows=2, 896/896)"

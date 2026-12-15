#!/bin/sh
# nmod_gqa_9_3_gate.sh - real-shape 9 Q / 3 KV GQA (one token).
#
# Builds src/tests/nmod_gqa_9_3_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.
#
# model=576, head=64, n_q=9, n_kv=3.  Wq/Wk zero, Wv=I64 shared by all KV
# heads, Wo=I576.  All nine contexts are 1, concat=1, residual x=3.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nmod_gqa_9_3.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nmod_gqa_9_3: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nmod_gqa.nas ] || fail "missing src/lib/nmod_gqa.nas"
[ -f src/tests/nmod_gqa_9_3_test.nas ] || fail "missing test image"
grep -q '^nmod_gqa:' src/lib/nmod_gqa.nas || fail "missing nmod_gqa"
grep -q '@nmod_gqa' src/tests/nmod_gqa_9_3_test.nas || fail "test does not call nmod_gqa"
grep -q '0x4E415147' src/tests/nmod_gqa_9_3_test.nas || fail "no GQAN context"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nmod_gqa_9_3_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nmod_gqa nmod_attn nq4_gemv_n nmod_rmsnorm; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 300 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 512 \
  --steps 200000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "9/3 GQA self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nmod_gqa_9_3: PASS (model 576/head 64, 9 Q / 3 KV, shared K/V, residual x=3)"

#!/bin/sh
# nmod_gqa2_gate.sh - two-query-head / one-KV-head GQA sublayer.
#
# Builds src/tests/nmod_gqa2_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.
#
# x=2 (model 64, head 32).  Wq1/Wq2/Wk zero, Wv=[I32|0], Wo=I64.  V=1 for
# both heads, contexts=1, concat=1, residual x=3 for all 64.  Proves shared
# K/V, two Q heads, concatenation and Wo.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nmod_gqa2.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nmod_gqa2: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nmod_gqa2.nas ] || fail "missing src/lib/nmod_gqa2.nas"
[ -f src/tests/nmod_gqa2_test.nas ] || fail "missing test image"
grep -q '^nmod_gqa2:' src/lib/nmod_gqa2.nas || fail "missing gqa2"
grep -q '@nmod_gqa2' src/tests/nmod_gqa2_test.nas || fail "test does not call gqa2"
grep -q '0x32415147' src/tests/nmod_gqa2_test.nas || fail "no GQA2 context"
grep -q '0x40400000' src/tests/nmod_gqa2_test.nas || fail "no 3.0 expected"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nmod_gqa2_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nmod_gqa2 nmod_attn nq4_gemv_n nmod_rmsnorm; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 180 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 128 \
  --steps 30000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "GQA2 self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nmod_gqa2: PASS (2 Q heads, shared K/V, concat+Wo, residual x=3)"

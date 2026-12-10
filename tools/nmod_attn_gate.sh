#!/bin/sh
# nmod_attn_gate.sh - multi-token causal attention over f32 Q/K/V.
#
# Builds src/tests/nmod_attn_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.
#
# Q=K=0 (uniform scores), V rows 1/2/3/4.  Causal outputs per token:
# 1.0/1.5/2.0/2.5; non-causal every token is 2.5.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nmod_attn.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nmod_attn: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nmod_attn.nas ] || fail "missing src/lib/nmod_attn.nas"
[ -f src/tests/nmod_attn_test.nas ] || fail "missing test image"
grep -q '^nmod_attn:' src/lib/nmod_attn.nas || fail "missing nmod_attn"
grep -q '@nmod_attn' src/tests/nmod_attn_test.nas || fail "test does not call nmod_attn"
grep -q '0x3FC00000' src/tests/nmod_attn_test.nas || fail "no 1.5 causal"
grep -q '0x40200000' src/tests/nmod_attn_test.nas || fail "no 2.5 causal"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nmod_attn_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

grep -q '^nmod_attn ' "$T/labels" || fail "missing image symbol nmod_attn"

timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "attention self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nmod_attn: PASS (causal 1.0/1.5/2.0/2.5, non-causal 2.5)"

#!/bin/sh
# ngguf_q6k_gate.sh - Q6_K GGUF parse -> 53-word padded copy -> dot/GEMV.
#
# Builds src/tests/ngguf_q6k_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links ngguf.nas, nq4.nas and
# nmodel_gguf.nas.
#
# Proves: one Q6_K tensor parses with dtype 14/1 block/abs 64/size 210;
# ngguf_q6k_to_blocks copies 210 bytes into a 53-word padded slot;
# nq6k_dot256 is -1820.0 and nmod_gemv_gguf dispatches the same record for
# -1820.0.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/ngguf_q6k.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "ngguf_q6k: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/ngguf.nas ] || fail "missing src/lib/ngguf.nas"
[ -f src/lib/nmodel_gguf.nas ] || fail "missing src/lib/nmodel_gguf.nas"
[ -f src/tests/ngguf_q6k_test.nas ] || fail "missing test image"
grep -q '^ngguf_q6k_to_blocks:' src/lib/ngguf.nas || fail "missing q6k copy"
grep -q '@ngguf_q6k_to_blocks' src/tests/ngguf_q6k_test.nas || fail "no q6k copy call"
grep -q '@nmod_gemv_gguf' src/tests/ngguf_q6k_test.nas || fail "no nmod dispatch call"
grep -q '0x7A5D4023' src/tests/ngguf_q6k_test.nas || fail "no Q6_K ql payload"
grep -q '0xC4E38000' src/tests/ngguf_q6k_test.nas || fail "no -1820.0 dot"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/ngguf_q6k_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in ngguf_parse ngguf_q6k_to_blocks nq6k_dot256 nq6k_gemv nmod_gemv_gguf; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 120 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "GGUF Q6_K self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "ngguf_q6k: PASS (parse dtype 14, 53-word padded copy, dot -1820.0, nmod dispatch -1820.0)"

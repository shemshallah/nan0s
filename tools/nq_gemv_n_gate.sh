#!/bin/sh
# nq_gemv_n_gate.sh - multi-block-per-row GEMV.
#
# Builds src/tests/nq_gemv_n_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links the real src/lib/nq4.nas.
#
# Proves: two Q4_1 blocks per row over two rows with all-ones acts gives
# 896.0/896.0 (448+448), and blocks_per_row=0 is rejected with -1.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nq_gemv_n.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nq_gemv_n: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nq4.nas ] || fail "missing src/lib/nq4.nas"
[ -f src/tests/nq_gemv_n_test.nas ] || fail "missing test image"
grep -q '^nq_gemv_n:' src/lib/nq4.nas || fail "missing nq_gemv_n"
grep -q '^nq4_1_gemv_n:' src/lib/nq4.nas || fail "missing nq4_1_gemv_n"
grep -q '@nq4_1_gemv_n' src/tests/nq_gemv_n_test.nas || fail "test does not call nq4_1_gemv_n"
grep -q '0x44600000' src/tests/nq_gemv_n_test.nas || fail "no 896.0 expected"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nq_gemv_n_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nq_gemv_n nq4_1_gemv_n; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "multi-block GEMV self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nq_gemv_n: PASS (2 rows x 2 blocks, Q4_1 896/896, zero blocks-per-row rejected)"

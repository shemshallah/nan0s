#!/bin/sh
# nq_gemv_n_256_gate.sh - multi-block rows for Q4_K/Q6_K.
#
# Builds src/tests/nq_gemv_n_256_test.nas with the NaN-native assembler and runs it on
# the aarch64/android nan_cli NaN machine.
#
# Proves: Q4_K two 256-weight blocks per row -> 16272.0; Q6_K two 53-word
# padded blocks per row -> -3640.0.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nq_gemv_n_256.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nq_gemv_n_256: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nq4.nas ] || fail "missing src/lib/nq4.nas"
[ -f src/tests/nq_gemv_n_256_test.nas ] || fail "missing test image"
for sym in nq4k_gemv_n nq6k_gemv_n; do
  grep -q "^$sym:" src/lib/nq4.nas || fail "missing $sym"
  grep -q "@$sym" src/tests/nq_gemv_n_256_test.nas || fail "test does not call $sym"
done
grep -q '0x467E4000' src/tests/nq_gemv_n_256_test.nas || fail "no 16272.0"
grep -q '0xC5638000' src/tests/nq_gemv_n_256_test.nas || fail "no -3640.0"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nq_gemv_n_256_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nq4k_gemv_n nq6k_gemv_n; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 120 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "Q4_K/Q6_K multi-block self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nq_gemv_n_256: PASS (Q4_K 2x256 -> 16272.0, Q6_K 2x53-word -> -3640.0)"

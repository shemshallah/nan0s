#!/bin/sh
# nq6k_gate.sh - exact Q6_K byte-addressed dequantization.
#
# Builds src/tests/nq6k_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links the real src/lib/nq4.nas.
#
# Proves: a 210-byte Q6_K block (ql 0..127, qh 128..191, scales 192..207,
# f16 d at 208) dequantizes as y = d*signed_scale*(q-32) for both 128-weight
# groups, all four parts, both halves, and the 256-boundary NaN.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nq6k.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nq6k: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nq4.nas ] || fail "missing src/lib/nq4.nas"
[ -f src/tests/nq6k_test.nas ] || fail "missing test image"
grep -q '^nq6k_dequant:' src/lib/nq4.nas || fail "missing nq6k_dequant"
grep -q '@nq6k_dequant' src/tests/nq6k_test.nas || fail "test does not call nq6k_dequant"
grep -q '0x7A5D4023' src/tests/nq6k_test.nas || fail "no Q6_K ql payload"
grep -q '0x00003C00' src/tests/nq6k_test.nas || fail "no f16 d = 1.0"
grep -q '0xC1500000' src/tests/nq6k_test.nas || fail "no -13.0 case"
grep -q '0x7FC00000' src/tests/nq6k_test.nas || fail "no 256-boundary NaN"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nq6k_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

grep -q '^nq6k_dequant ' "$T/labels" || fail "missing image symbol nq6k_dequant"

timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "Q6_K self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nq6k: PASS (byte-addressed Q6_K, both groups, four parts, signed scales, 256-boundary NaN)"

#!/bin/sh
# ngguf_plan_gate.sh - mixed-type per-tensor dispatch table.
#
# Builds src/tests/ngguf_plan_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links the real ngguf.nas.
#
# Proves ngguf_tensor_plan returns family/converted-words/source-bytes for
# F32, F16, Q4_0, Q4_1, Q5_0, Q5_1, Q8_0 and BF16, and rejects bad magic or
# an unknown dtype.  Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/ngguf_plan.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "ngguf_plan: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/ngguf.nas ] || fail "missing src/lib/ngguf.nas"
[ -f src/tests/ngguf_plan_test.nas ] || fail "missing test image"
grep -q '^ngguf_tensor_plan:' src/lib/ngguf.nas || fail "missing plan"
grep -q '@ngguf_tensor_plan' src/tests/ngguf_plan_test.nas || fail "test does not call plan"
grep -q '0x4554474E' src/tests/ngguf_plan_test.nas || fail "no tensor magic"
grep -q 'r_q41' src/tests/ngguf_plan_test.nas || fail "no Q4_1 case"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/ngguf_plan_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

grep -q '^ngguf_tensor_plan ' "$T/labels" || fail "missing image symbol plan"

timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "plan self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "ngguf_plan: PASS (Q4_0/Q4_1/Q5_0/Q5_1/Q8_0/Q4_K/Q6_K/F32/F16/BF16 dispatch, bad magic/dtype rejected)"

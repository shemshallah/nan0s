#!/bin/sh
# a64_neon_enc_gate.sh - exact A64 NEON encoder words from a64.nas.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_neon_enc.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "a64_neon_enc: FAIL ($*)" >&2; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_neon_enc_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/e" || fail "no word count"
timeout 30 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 16 \
  --steps 1000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "encoder words did not prove O"; }
printf 'O\n'
echo "a64_neon_enc: PASS (ldr q/str q/sdot/addv/scvtf/fmul/fadd exact words)"

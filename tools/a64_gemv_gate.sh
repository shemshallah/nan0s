#!/bin/sh
# a64_gemv_gate.sh - NaN-emitted native NEON Q4xQ8 dot via EXECN.
# Packed test blob at 0x43D90000: 128 weights (1), 128 acts (127), scale 1/127.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_gemv: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_gemv.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "a64_gemv: FAIL ($*)" >&2; exit 1; }
awk -f tools/nmk.awk -v CMD=emit src/tests/a64_gemv_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/e" || fail "no word count"
A64_CPU=${A64_CPU:-max} TMPDIR="$T" timeout 60 sh tools/a64_run.sh "$T/t.nan" 20 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "O" ] || {
  echo "--- a64 serial ---" >&2; cat -v "$T/out" >&2
  tail -4 "$T/err" >&2; fail "native NEON dot did not prove O"; }
printf 'O\n'
echo "a64_gemv: PASS (NaN->A64 NEON sdot block via EXECN, 128-weight Q4xQ8 dot = 128.0)"

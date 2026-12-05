#!/bin/sh
# a64_row_gate.sh - NaN-emitted native NEON 576-wide row GEMV via EXECN.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_row: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_row.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "a64_row: FAIL ($*)" >&2; exit 1; }
awk -f tools/nmk.awk -v CMD=emit src/tests/a64_row_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/e" || fail "no word count"
A64_CPU=${A64_CPU:-max} TMPDIR="$T" timeout 60 sh tools/a64_run.sh "$T/t.nan" 20 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "O" ] || {
  echo "--- a64 serial ---" >&2; cat -v "$T/out" >&2
  tail -4 "$T/err" >&2; fail "native row GEMV did not prove O"; }
printf 'O\n'
echo "a64_row: PASS (NaN->A64 NEON 576-wide Q4xQ8 row = 576.0)"

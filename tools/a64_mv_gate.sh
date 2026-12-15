#!/bin/sh
# a64_mv_gate.sh - NaN-emitted native NEON Q4xQ8 row GEMV with per-block scales.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_mv: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_mv.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "a64_mv: FAIL ($*)" >&2; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_mv_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/e" || fail "no word count"
A64_CPU=${A64_CPU:-max} TMPDIR="$T" timeout 60 sh tools/a64_run.sh "$T/t.nan" 20 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "O" ] || {
  echo "--- a64 serial ---" >&2; cat -v "$T/out" >&2
  tail -4 "$T/err" >&2; fail "native row GEMV mismatch"; }
printf 'O\n'
echo "a64_mv: PASS (2 rows x 2 chunks, per-block Q4/Q8 scales, -156.0 and 2336.0)"

#!/bin/sh
# a64_vec_gate.sh - A64 product core vector family + full Q4xQ8 dot.
# Runs the NaN guest on the NaN-native AArch64 core under QEMU.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_vec: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_vec.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "a64_vec: FAIL ($*)" >&2; exit 1; }

sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_vec_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/e" || fail "no word count"

TMPDIR="$T" timeout 60 sh tools/a64_run.sh "$T/t.nan" 20 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "O" ] || {
  echo "--- a64 serial ---" >&2; cat -v "$T/out" >&2
  tail -4 "$T/err" >&2; fail "A64 vector/dot did not prove O"; }
printf 'O\n'
echo "a64_vec: PASS (A64 core VLOAD/VDP4B4/VGET/VSET/VBCAST/VADD32 + FP, Q4xQ8 dot = 128.0)"

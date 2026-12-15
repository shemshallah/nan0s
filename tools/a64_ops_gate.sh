#!/bin/sh
# a64_ops_gate.sh - NOP, DP4B and OUTSW on the A64 core (x86_64 is gold).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_ops: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_ops.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_ops: FAIL ($*)" >&2; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_ops_test.nas > "$T/t.nan" 2> "$T/e" || { cat "$T/e" >&2; fail emit; }
A64_CPU=${A64_CPU:-max} A64_MEM=512M TMPDIR="$T" timeout 30 sh tools/a64_run.sh "$T/t.nan" 20 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "P" ] || { echo "got: $got" >&2; cat -v "$T/out" >&2; fail "NOP/DP4B/OUTSW"; }
printf '%s\n' "$got"
# Console/text-plane regression (VPOKE/VPEEK text mode, DISPQ, DISPSET clear, KEYQ).
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_console_test.nas > "$T/c.nan" 2> "$T/ce" || { cat "$T/ce" >&2; fail emit-console; }
A64_CPU=${A64_CPU:-max} A64_MEM=512M TMPDIR="$T" timeout 30 sh tools/a64_run.sh "$T/c.nan" 20 > "$T/cout" 2> "$T/cerr" || true
grep -q 'NaN/0S console PASS' "$T/cout" || { cat -v "$T/cout" >&2; fail "console regression"; }
echo "a64_ops: PASS (NOP, DP4B signed dot + Z flag, OUTSW count/port/addr and no writeback)"
echo "a64_ops: PASS (console VPOKE/VPEEK text mode, DISPQ, DISPSET clear, KEYQ)"

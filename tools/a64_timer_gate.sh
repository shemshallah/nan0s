#!/bin/sh
# a64_timer_gate.sh - KABI timer IRQ delivery (cause=1) on A64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_timer: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_timer.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_timer: FAIL ($*)" >&2; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_timer_test.nas > "$T/t.nan" 2> "$T/e" || { cat "$T/e" >&2; fail emit; }
A64_CPU=${A64_CPU:-max} A64_MEM=512M TMPDIR="$T" timeout 30 sh tools/a64_run.sh "$T/t.nan" 20 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "P" ] || { echo "got: $got" >&2; cat -v "$T/out" >&2; fail "timer IRQ cadence"; }
printf '%s\n' "$got"
echo "a64_timer: PASS (interval countdown, cause=1 frame, kernel entry per interval, SVCRET resume)"

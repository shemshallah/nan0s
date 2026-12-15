#!/bin/sh
# a64_timer_stack_gate.sh - timer SVCRET must be software-stack neutral:
# nested CALLs with ST/ADD r14 frames and SUB/LD r15 epilogues (the
# wm_kcall shape) under timer intervals 2 and 7, with the kernel entry
# copying the 24-word frame via BCOPY to a slot and back (the
# nsch_sched_save_switch shape).  Checks r14 balance, r0==0 in user
# mode and frame[0]==0 at trap time after every call.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_timer_stack: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_timer_stack.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_timer_stack: FAIL ($*)" >&2; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_timer_stack_test.nas > "$T/t.nan" 2> "$T/e" || { cat "$T/e" >&2; fail emit; }
A64_CPU=${A64_CPU:-max} A64_MEM=512M TMPDIR="$T" timeout 60 sh tools/a64_run.sh "$T/t.nan" 40 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "P" ] || { echo "got: $got" >&2; cat -v "$T/out" >&2; fail "timer stack balance"; }
printf '%s\n' "$got"
echo "a64_timer_stack: PASS (SVCRET stack-neutral at intervals 2/7, frame BCOPY round-trip, r0/frame0 zero)"

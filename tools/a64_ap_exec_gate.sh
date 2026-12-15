#!/bin/sh
# a64_ap_exec_gate.sh - AP guest execution on the A64 core: the BSP
# dispatches a NaN task to AP 1 (OUTL 0x4E10, descriptor {ap,pc,sp,
# status}); the AP interprets it with a private register file and posts
# the result.  Expects "O" at -smp 2.  A single-CPU run must print "S".
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_ap_exec: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_ap_exec.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_ap_exec: FAIL ($*)" >&2; exit 1; }

sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_ap_exec_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail emit; }
TMPDIR="$T" sh tools/mkimg_nan.sh "$T/t.nan" "$T/og.bin" >/dev/null 2>&1 || fail mkimg
run() { # smp want
  cat src/tests/kan16_a64_core.bin > "$T/blob.bin"
  truncate -s 524288 "$T/blob.bin"
  cat "$T/og.bin" >> "$T/blob.bin"
  timeout 60 qemu-system-aarch64 -M virt -m 512M -cpu max -smp "$1" -semihosting \
    -nographic -kernel "$T/blob.bin" -serial file:"$T/s.$1" -monitor none >/dev/null 2>&1 || true
  got=$(tr -d '\r' < "$T/s.$1" | sed '/^$/d' | head -1)
  [ "$got" = "$2" ] || { cat -v "$T/s.$1" >&2; fail "-smp $1 got '$got' want '$2'"; }
  echo "a64_ap_exec: -smp $1 -> $2"
}
run 1 S
run 2 O
run 4 O
echo "a64_ap_exec: PASS (AP interprets a dispatched guest task; result verified)"

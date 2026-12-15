#!/bin/sh
# native_ap_guest_gate.sh - every AP executes real guest NaN code.
#
# CPU0 publishes entry PC 0x1000 and guest stack 0x3C000 through the nansmp
# mailbox ports (0x4E10/0x4E11), fences, sets go (0x4E12), and HALTs.  Every
# AP wakes from the park loop, aliases virtual 0x8000 to a private interpreter
# state page via paging, and runs the guest program at word 0x1000: 1000
# atomic fetch-adds on the shared word 0x20000.  APIC id 1 waits for all APs
# and prints "AP <total>" (1000 on 2 CPUs, 3000 on 4) and OK.  A single CPU
# prints "AP 00000000" (no AP to run the program).
#
# Runs on both native host cores: i386 flat protected mode and x86-64 long
# mode with per-AP 4-level page tables.  The x64 core's SPEL marker is
# stripped.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/native_ap_guest.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

CLI32=qemu-system-i386
CLI64=qemu-system-x86_64
command -v "$CLI32" >/dev/null 2>&1 || { echo "native_ap_guest: SKIP (no i386 qemu)"; exit 0; }
command -v "$CLI64" >/dev/null 2>&1 || { echo "native_ap_guest: SKIP (no x86_64 qemu)"; exit 0; }

sh tools/nasm0_nan.sh -v CMD=emit src/tests/smp_ap_guest_test.nas > "$T/test.nan" 2> "$T/e" ||
  { cat "$T/e" >&2; exit 1; }

build() { # gold out
  g=$1; out=$2
  LC_ALL=C sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD="$g" \
    -v GUEST="$T/test.nan" -v CARTS=/dev/null \
    -v OUTB="$T/b.bin" -v OUTG="$T/g.bin" >/dev/null 2> "$T/mk.err" ||
    { cat "$T/mk.err" >&2; exit 1; }
  cat "$T/b.bin" "$T/g.bin" > "$out"
  sz=$(wc -c < "$out"); rem=$((sz % 512))
  [ "$rem" -eq 0 ] || dd if=/dev/zero bs=1 count=$((512 - rem)) >> "$out"
  sh tools/manifest_build.sh "$out" >/dev/null 2> "$T/man.err" ||
    { cat "$T/man.err" >&2; exit 1; }
}

run() { # qemu img ncpu out
  q=$1; img=$2; n=$3; out=$4
  truncate -s 1474560 "$T/floppy.img"
  dd if="$img" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none
  rm -f "$out"
  timeout 30 "$q" -m 512 -smp "$n" \
    -drive format=raw,if=floppy,file="$T/floppy.img" \
    -drive format=raw,if=ide,file="$img" \
    -boot a -display none -serial file:"$out" \
    -device isa-debug-exit,iobase=0xf4,iosize=0x04 -no-reboot \
    >/dev/null 2> "$T/q.err" || true
  if [ "$q" = "$CLI64" ]; then
    sed 's/^SPEL//' "$out" > "$out.tmp"; mv "$out.tmp" "$out"
  fi
  if grep -q '!O\|!G\|!A' "$out"; then
    echo "native_ap_guest: FAIL ($n CPUs, native trap)"; cat -v "$out" >&2; exit 1
  fi
}

check() { # label got want
  label=$1; got=$2; want=$3
  printf '%s' "$want" > "$T/want"
  cmp -s "$got" "$T/want" ||
    { echo "native_ap_guest: FAIL ($label)"; cat -v "$got" >&2; exit 1; }
}

build src/native/nan16_x86.nan "$T/i386.img"
build src/native/nan16_x64.nan "$T/x64.img"

run "$CLI32" "$T/i386.img" 1 "$T/i386.1.com"
check "i386 -smp 1" "$T/i386.1.com" 'AP 00000000
OK
'
run "$CLI32" "$T/i386.img" 2 "$T/i386.2.com"
check "i386 -smp 2" "$T/i386.2.com" 'AP 000003E8
OK
'
run "$CLI32" "$T/i386.img" 4 "$T/i386.4.com"
check "i386 -smp 4" "$T/i386.4.com" 'AP 00000BB8
OK
'

run "$CLI64" "$T/x64.img" 1 "$T/x64.1.com"
check "x64 -smp 1" "$T/x64.1.com" 'AP 00000000
OK
'
run "$CLI64" "$T/x64.img" 2 "$T/x64.2.com"
check "x64 -smp 2" "$T/x64.2.com" 'AP 000003E8
OK
'
run "$CLI64" "$T/x64.img" 4 "$T/x64.4.com"
check "x64 -smp 4" "$T/x64.4.com" 'AP 00000BB8
OK
'

echo "native_ap_guest: PASS (every AP runs 1000 guest fetch-adds on private paged state; i386+x64 1/2/4 CPUs)"

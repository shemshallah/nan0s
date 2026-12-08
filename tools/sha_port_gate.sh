#!/bin/sh
# sha_port_gate.sh - prove the SHA-256 guest service on both native cores.
#
# Hashes the four bytes "abc\0" and compares the printed digest with the NIST
# vector.  The i386 core runs with -m 128; the x64 core with -m 512.  The
# service scratch is at 64 MiB, inside both VMs.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/sha_port_gate.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

EXPECT=DC1114CD074914BD872CC1F9A23EC910EA2203BC79779AB2E17DA25782A624FC

sh tools/nasm0_nan.sh -v CMD=emit src/tests/sha_port_test.nas > "$T/g.nan" 2> "$T/asm.err" ||
  { echo "sha_port_gate: FAIL (assemble)" >&2; cat "$T/asm.err" >&2; exit 1; }

build_image() { # GOLD OUT
  sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD="$1" -v GUEST="$T/g.nan" \
    -v CARTS=/dev/null -v OUTB="$T/b.bin" -v OUTG="$T/g.bin" 2> "$T/mk.err" ||
    { echo "sha_port_gate: FAIL (mkimg)" >&2; cat "$T/mk.err" >&2; exit 1; }
  cat "$T/b.bin" "$T/g.bin" > "$2"
  sz=$(wc -c < "$2"); rem=$((sz % 512))
  [ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$2"
  sh tools/manifest_build.sh "$2" >/dev/null 2> "$T/man.err" ||
    { echo "sha_port_gate: FAIL (manifest)" >&2; cat "$T/man.err" >&2; exit 1; }
}

run_core() { # QEMU IMAGE MEM SERIAL
  truncate -s 1474560 "$T/floppy.img"
  dd if="$2" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none
  rm -f "$4"
  timeout 25 "$1" -m "$3" \
    -drive format=raw,if=floppy,file="$T/floppy.img" \
    -drive format=raw,if=ide,file="$2" \
    -boot a -display none -serial file:"$4" -no-reboot \
    >/dev/null 2>&1 || true
}

check() { # GOLD QEMU MEM LABEL
  [ -f "$1" ] || { echo "sha_port_gate: FAIL (missing $1)" >&2; exit 1; }
  build_image "$1" "$T/img"
  run_core "$2" "$T/img" "$3" "$T/ser"
  GOT=$(tr -d '\0\r\n' < "$T/ser" | sed 's/SPEL//g' | head -c 64)
  [ "$GOT" = "$EXPECT" ] ||
    { echo "sha_port_gate: FAIL $4 (got ${GOT:-nothing})" >&2; exit 1; }
  echo "sha_port_gate: PASS $4 (SHA-256 of 61 62 63 00)"
}

if command -v qemu-system-i386 >/dev/null 2>&1; then
  check src/native/nan16_x86.nan qemu-system-i386 128 i386
else
  echo "sha_port_gate: SKIP i386 (no qemu-system-i386)"
fi
if command -v qemu-system-x86_64 >/dev/null 2>&1; then
  check src/native/nan16_x64.nan qemu-system-x86_64 512 x64
else
  echo "sha_port_gate: SKIP x64 (no qemu-system-x86_64)"
fi
echo "sha_port_gate: PASS"

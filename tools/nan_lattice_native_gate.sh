#!/bin/sh
# nan_lattice_native_gate.sh - the same FLIP/LSTEP guest on every machine.
#
#   C oracle (nan_cli), native i386 (kboot0+kan16), native x86-64, native
#   AArch64, and the NaN-coded n16i interpreter.  Every path must print P.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nan_lattice_native.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
fail() { echo "nan_lattice_native: FAIL ($*)" >&2; exit 1; }
skip() { echo "nan_lattice_native: SKIP ($*)"; exit 0; }

GUEST=src/tests/lattice_ops_test.nas
N16I_GUEST=src/tests/lattice_ops_n16i_test.nas

emit() { # src out
  sh tools/nasm0_nan.sh -v CMD=emit "$1" > "$2" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "emit $1"; }
}

# 1. Portable C core is always the semantic reference.
emit "$GUEST" "$T/g.nan"
./aarch64/android/nan_cli --img "$T/g.nan" --mem 64 --steps 2000000 \
  --serial > "$T/c.out" 2>/dev/null || true
head -1 "$T/c.out" | grep -qx P || { cat -v "$T/c.out" | head -3 >&2; fail "C core"; }
echo "nan_lattice_native: C core P"

# 2. Native i386 through kboot0+kan16 (src/native/nan16_x86.nan).
if command -v qemu-system-i386 >/dev/null 2>&1; then
  NAN0S_GUEST_ARCH=32 NAN0S_GUEST_MEM32=512 NAN0S_TMP="$T" \
    sh tools/nan0s_guest_gate.sh "$GUEST" P > "$T/i386.out" 2>&1 ||
    { cat "$T/i386.out" >&2; fail "i386 core"; }
  echo "nan_lattice_native: i386 core P"
else
  echo "nan_lattice_native: i386 SKIP (no qemu-system-i386)"
fi

# 3. Native x86-64 long-mode core.
if command -v qemu-system-x86_64 >/dev/null 2>&1; then
  emit "$GUEST" "$T/x64gan.nan"
  sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
    -v GUEST="$T/x64gan.nan" -v CARTS=/dev/null \
    -v OUTB="$T/x64.b" -v OUTG="$T/x64.g" > "$T/x64.mk" 2>&1 ||
    { cat "$T/x64.mk" >&2; fail "x64 mkimg"; }
  cat "$T/x64.b" "$T/x64.g" > "$T/x64.img"
  sz=$(wc -c < "$T/x64.img"); rem=$((sz % 512))
  [ "$rem" -eq 0 ] || dd if=/dev/zero bs=1 count=$((512 - rem)) >> "$T/x64.img" 2>/dev/null
  sh tools/manifest_build.sh "$T/x64.img" > /dev/null 2> "$T/x64.man" ||
    { cat "$T/x64.man" >&2; fail "x64 manifest"; }
  truncate -s 1474560 "$T/x64.floppy"
  dd if="$T/x64.img" of="$T/x64.floppy" conv=notrunc bs=512 count=2880 status=none
  timeout 120 qemu-system-x86_64 -m 512 \
    -drive format=raw,if=floppy,file="$T/x64.floppy" \
    -drive format=raw,if=ide,file="$T/x64.img" \
    -boot a -display none -serial file:"$T/x64.ser" -no-reboot >/dev/null 2>&1 || true
  sed 's/^SPEL//' "$T/x64.ser" | head -1 | grep -qx P ||
    { cat -v "$T/x64.ser" | head -5 >&2; fail "x64 core"; }
  echo "nan_lattice_native: x64 core P"
else
  echo "nan_lattice_native: x64 SKIP (no qemu-system-x86_64)"
fi

# 4. Native AArch64 core (a64asm + qemu virt).
if command -v qemu-system-aarch64 >/dev/null 2>&1; then
  A64_CPU=${A64_CPU:-max} A64_MEM=512M TMPDIR="$T" timeout 120 \
    sh tools/a64_run.sh "$T/g.nan" 30 > "$T/a64.out" 2> "$T/a64.err" ||
    { cat "$T/a64.err" >&2; fail "A64 core"; }
  head -1 "$T/a64.out" | tr -d '\r' | grep -qx P ||
    { cat -v "$T/a64.out" | head -5 >&2; fail "A64 core"; }
  echo "nan_lattice_native: A64 core P"
else
  echo "nan_lattice_native: A64 SKIP (no qemu-system-aarch64)"
fi

# 5. n16i (the NaN-coded interpreter) executes the same matrix.
emit "$N16I_GUEST" "$T/n16i.nan"
./aarch64/android/nan_cli --img "$T/n16i.nan" --mem 64 --steps 20000000 \
  --serial > "$T/n16i.out" 2>/dev/null || true
head -1 "$T/n16i.out" | grep -qx P ||
  { cat -v "$T/n16i.out" | head -3 >&2; fail "n16i (C core)"; }
echo "nan_lattice_native: n16i P"

echo "nan_lattice_native: PASS (C, i386, x64, A64, n16i agree on FLIP/LSTEP)"

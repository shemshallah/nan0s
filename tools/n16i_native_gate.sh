#!/bin/sh
# n16i_native_gate.sh - fast native-core proof for n16i (the NaN16 interpreter
# written in NaN16).  The full differential suite lives in n16i_test.nas and
# the C oracle path; this gate boots the tiny FLIP/LSTEP matrix under n16i on
# the native i386 and x86-64 cores and requires P.  No S1 harness.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/n16i_native.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
fail() { echo "n16i_native: FAIL ($*)" >&2; exit 1; }

[ -f src/tests/lattice_ops_n16i_test.nas ] || fail "missing guest"

# 1. Portable C core reference (fast).
sh tools/nasm0_nan.sh -v CMD=emit src/tests/lattice_ops_n16i_test.nas \
  > "$T/g.nan" 2> "$T/e" || { cat "$T/e" >&2; fail emit; }
./aarch64/android/nan_cli --img "$T/g.nan" --mem 64 --steps 20000000 \
  --serial > "$T/c.out" 2>/dev/null || true
head -1 "$T/c.out" | grep -qx P || { cat -v "$T/c.out" | head -3 >&2; fail "C core"; }
echo "n16i_native: C core P"

# 2. Native i386.
if command -v qemu-system-i386 >/dev/null 2>&1; then
  NAN0S_GUEST_ARCH=32 NAN0S_GUEST_MEM32=512 NAN0S_GUEST_TIMEOUT=8 NAN0S_TMP="$T" \
    sh tools/nan0s_guest_gate.sh src/tests/lattice_ops_n16i_test.nas P \
    > "$T/i386.out" 2>&1 || { cat "$T/i386.out" >&2; fail "i386"; }
  echo "n16i_native: i386 core P"
else
  echo "n16i_native: i386 SKIP (no qemu-system-i386)"
fi

# 3. Native x86-64.
if command -v qemu-system-x86_64 >/dev/null 2>&1; then
  sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
    -v GUEST="$T/g.nan" -v CARTS=/dev/null \
    -v OUTB="$T/b" -v OUTG="$T/g2" > "$T/mk.log" 2>&1 ||
    { cat "$T/mk.log" >&2; fail "mkimg"; }
  cat "$T/b" "$T/g2" > "$T/full.img"
  sz=$(wc -c < "$T/full.img"); rem=$((sz % 512))
  [ "$rem" -eq 0 ] || dd if=/dev/zero bs=1 count=$((512 - rem)) >> "$T/full.img" 2>/dev/null
  sh tools/manifest_build.sh "$T/full.img" >/dev/null 2> "$T/man.err" ||
    { cat "$T/man.err" >&2; fail manifest; }
  truncate -s 1474560 "$T/floppy.img"
  dd if="$T/full.img" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none
  timeout 12 qemu-system-x86_64 -m 512 \
    -drive format=raw,if=floppy,file="$T/floppy.img" \
    -drive format=raw,if=ide,file="$T/full.img" \
    -boot a -display none -serial file:"$T/x.ser" -no-reboot >/dev/null 2>&1 || true
  sed 's/^SPEL//' "$T/x.ser" | head -1 | grep -qx P ||
    { cat -v "$T/x.ser" | head -5 >&2; fail "x64"; }
  echo "n16i_native: x64 core P"
else
  echo "n16i_native: x64 SKIP (no qemu-system-x86_64)"
fi

echo "n16i_native: PASS (n16i ran the FLIP/LSTEP matrix on the native cores)"

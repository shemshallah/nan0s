#!/bin/sh
# la57_bank_gate.sh - PML5[1] high-word bank alias.
#
# Boots a signed x64 image under -cpu max,la57=on, sets ADDRX=8192
# (256 TiB + 4 GiB), uses ADDRH=5, and verifies the virtual window aliases
# physical 0x4800000.  This path is non-canonical without LA57.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/la57_bank.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

QEMU=${QEMU_X64:-qemu-system-x86_64}
command -v "$QEMU" >/dev/null 2>&1 || { echo "la57_bank: SKIP (no $QEMU)"; exit 0; }
[ -f src/native/nan16_x64.nan ] || { echo "la57_bank: SKIP (no x64 GOLD)"; exit 0; }

fail() { echo "la57_bank: FAIL: $*" >&2; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/addr_h5_la57.nas \
  > "$T/t.nan" 2> "$T/nmk.err" || { cat "$T/nmk.err" >&2; fail "nmk"; }
sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
  -v GUEST="$T/t.nan" -v CARTS=/dev/null \
  -v OUTB="$T/b.bin" -v OUTG="$T/g.bin" 2> "$T/mk.err" ||
  { cat "$T/mk.err" >&2; fail "mkimg"; }
cat "$T/b.bin" "$T/g.bin" > "$T/img"
sz=$(wc -c < "$T/img"); rem=$((sz % 512))
[ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$T/img"
OTS_MASTER=tools/ots_dev_seed.hex sh tools/manifest_build.sh "$T/img" \
  > "$T/man.out" 2> "$T/man.err" || { cat "$T/man.err" >&2; fail "manifest"; }
truncate -s 1474560 "$T/floppy.img"
dd if="$T/img" of="$T/floppy.img" bs=512 count=2880 conv=notrunc status=none
rm -f "$T/ser"
timeout 60 "$QEMU" -m 512 -cpu max,la57=on -boot order=a \
  -drive format=raw,if=floppy,file="$T/floppy.img",readonly=on \
  -drive format=raw,if=ide,file="$T/img" \
  -display none -serial "file:$T/ser" -no-reboot >/dev/null 2>&1 || true
sed 's/^SPEL//' "$T/ser" > "$T/com" 2>/dev/null || true
grep -qx 'PASS' "$T/com" || {
  tail -c 300 "$T/ser" | cat -v >&2
  fail "PML5[1] high-word bank did not pass";
}
echo "la57_bank: PASS (ADDRX=8192, 256 TiB+4 GiB virtual -> physical 0x4800000)"

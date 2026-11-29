#!/bin/sh
# nansign_x64_gate.sh - the native signer runs on the x64 core and is exact.
#
# Builds a signer image with the x64 GOLD and the committed nansign guest,
# signs a copy of the shipped image on qemu-system-x86_64, and compares every
# byte with the original 32-bit-signed image.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/nansign_x64.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

QEMU=${QEMU_X64:-qemu-system-x86_64}
command -v "$QEMU" >/dev/null 2>&1 || {
  echo "nansign_x64_gate: SKIP ($QEMU absent)"; exit 0; }
[ -f src/native/nan16_x64.nan ] || {
  echo "nansign_x64_gate: SKIP (no x64 GOLD)"; exit 0; }

gawk -f tools/mkimg.awk -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
  -v GUEST=src/tools/nansign.nan -v CARTS=/dev/null \
  -v OUTB="$T/b.bin" -v OUTG="$T/g.bin" 2> "$T/mk.err" ||
  { echo "nansign_x64_gate: FAIL (mkimg)" >&2; cat "$T/mk.err" >&2; exit 1; }
cat "$T/b.bin" "$T/g.bin" > "$T/signer.img"
sz=$(wc -c < "$T/signer.img"); rem=$((sz % 512))
[ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$T/signer.img"
sh tools/manifest_build.sh "$T/signer.img" >/dev/null 2> "$T/man.err" ||
  { echo "nansign_x64_gate: FAIL (manifest)" >&2; cat "$T/man.err" >&2; exit 1; }

truncate -s 1474560 "$T/floppy.img"
dd if="$T/signer.img" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none
cp build/nan0s.img "$T/target.img"
cp build/nan0s.img "$T/orig.img"
SEED=build/ots/master.hex
[ -f "$SEED" ] || SEED=tools/ots_dev_seed.hex
{ printf 'NSK1'; tr -d ' \r\n' < "$SEED" | xxd -r -p; } > "$T/key.img"
truncate -s 512 "$T/key.img"

rm -f "$T/serial.txt"
"$QEMU" -m 512 \
  -drive format=raw,if=floppy,file="$T/floppy.img" \
  -drive format=raw,if=ide,index=0,file="$T/signer.img" \
  -drive format=raw,if=ide,index=1,file="$T/target.img" \
  -drive format=raw,if=ide,index=2,file="$T/key.img" \
  -boot a -display none -serial file:"$T/serial.txt" -no-reboot \
  >/dev/null 2>&1 &
qp=$!
found=0
for i in $(seq 1 60); do
  grep -aq ';SIGNED' "$T/serial.txt" 2>/dev/null && { found=1; break; }
  grep -aq ';NOKEY' "$T/serial.txt" 2>/dev/null && break
  kill -0 "$qp" 2>/dev/null || break
  sleep 1
done
kill "$qp" 2>/dev/null || true
wait "$qp" 2>/dev/null || true
[ "$found" -eq 1 ] ||
  { echo "nansign_x64_gate: FAIL (no ;SIGNED)" >&2; tail -c 120 "$T/serial.txt" 2>/dev/null | cat -v >&2; exit 1; }
cmp -s "$T/orig.img" "$T/target.img" ||
  { echo "nansign_x64_gate: FAIL (signed image differs)" >&2;
    cmp -l "$T/orig.img" "$T/target.img" | head -8 >&2; exit 1; }
echo "nansign_x64_gate: PASS (x64 signer reproduces the manifest and signature)"

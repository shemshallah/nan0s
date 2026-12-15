#!/bin/sh
# mem64_high_gate.sh - native mapping and access above 1 GiB physical RAM.
#
# Boots a 1536 MiB QEMU guest, builds the 5-level map, then maps a 2 MiB page
# at physical 1 GiB through a non-identity virtual address, writes and reads it
# back.  This is a real high-memory access, not just a page-table walk; it does
# not require 4 PiB of host RAM.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C

QEMU_BIN=${QEMU:-qemu-system-x86_64}
command -v "$QEMU_BIN" >/dev/null 2>&1 || {
  echo "mem64_high: SKIP (no $QEMU_BIN)"; exit 0; }

TMPBASE=${MEM64_TMP:-${TMPDIR:-/tmp}}
if ! mkdir -p "$TMPBASE" 2>/dev/null; then TMPBASE="$PWD/build"; mkdir -p "$TMPBASE"; fi
T="$TMPBASE/mem64_high.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

CC=${CC:-clang}
LD=${LD:-ld.lld}
OBJCOPY=${OBJCOPY:-llvm-objcopy}

"$CC" --target=x86_64-none-elf -c src/native64/mem64_boot.S -o "$T/boot.o"
"$CC" --target=x86_64-none-elf -std=gnu99 -O2 -Wall -Wextra \
  -ffreestanding -fno-builtin -fno-stack-protector -mno-red-zone \
  -mno-sse -mno-mmx -mno-avx -DMEM64_HIGH_PA=0x40000000ULL \
  -c src/tests/native64/mem64.c -o "$T/mem.o"
"$LD" -m elf_x86_64 -T src/native64/s1_kabi.ld -e _start \
  -o "$T/mem.elf" "$T/boot.o" "$T/mem.o"
"$OBJCOPY" -O binary "$T/mem.elf" "$T/mem.bin"
[ "$(wc -c < "$T/mem.bin")" -le 65536 ] || {
  echo "mem64_high: FAIL (kernel > 64 KiB)"; exit 1; }

"$CC" --target=i386-none-elf -c src/native64/s1_bootsec.S -o "$T/bootsec.o"
"$LD" -m elf_i386 --image-base=0 -Ttext=0x7C00 -e _start \
  -o "$T/bootsec.elf" "$T/bootsec.o"
"$OBJCOPY" -O binary "$T/bootsec.elf" "$T/bootsec.bin"
[ "$(wc -c < "$T/bootsec.bin")" -eq 512 ] || {
  echo "mem64_high: FAIL (bad boot fixture)"; exit 1; }
cat "$T/bootsec.bin" "$T/mem.bin" > "$T/img"
truncate -s 1474560 "$T/img"

set +e
timeout 300 "$QEMU_BIN" -cpu max,la57=on,phys-bits=52 -m 1536M \
  -drive format=raw,if=floppy,file="$T/img" -boot a \
  -device isa-debug-exit,iobase=0xf4,iosize=0x04 \
  -display none -serial "file:$T/com" -no-reboot >/dev/null 2>&1
set -e

echo "--- mem64_high COM1 ---"
cat "$T/com" 2>/dev/null || true
echo "-----------------------"

grep -q '^NAN0S MEM64 x86_64$' "$T/com" || {
  echo "mem64_high: FAIL (no banner)"; exit 1; }
grep -q '^MEM64 LEVELS=5 PHYS=52 VIRT=57$' "$T/com" || {
  echo "mem64_high: FAIL (not 5-level / 52-bit / 57-bit)"; exit 1; }
grep -q '^MEM64 HIGH OK PA=0x0000000040000000$' "$T/com" || {
  echo "mem64_high: FAIL (no high-memory access)"; exit 1; }
grep -q '^MEM64 PASS$' "$T/com" || {
  echo "mem64_high: FAIL (no PASS)"; exit 1; }

echo "mem64_high: PASS (1 GiB physical page mapped non-identically, written and read back)"

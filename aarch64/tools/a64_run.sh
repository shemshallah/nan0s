#!/bin/sh
# aarch64/tools/a64_run.sh GUEST.nan [SECS] - assemble the A64 core, pack core + guest words, run on qemu-system-aarch64 -M virt, print the UART.
set -e
cd "$(dirname "$0")/../.."
export LC_ALL=C
T="${TMPDIR:-/tmp}/a64run"; rm -rf "$T"; mkdir -p "$T"
head -c 6320 /dev/zero | xxd -p > "$T/gold0.hex"; : > "$T/nocarts.txt"
gawk -f tools/mkimg.awk -v GOLD="$T/gold0.hex" -v GUEST="$1" -v CARTS="${CARTS:-$T/nocarts.txt}" -v OUTB="$T/ob.bin" -v OUTG="$T/og.bin" >/dev/null
./aarch64/android/nan_cli --img src/nan/a64asm.nan --mem 64 \
  --load-bytes 0x80000:aarch64/native/kan16_a64.xa64 --steps 50000000 \
  --serial > "$T/a64.raw" 2> "$T/a64.err"
head -c 2 "$T/a64.raw" | grep -q Y || { echo "a64_run: assembler failed" >&2; tail -3 "$T/a64.err" >&2; exit 1; }
tail -n +2 "$T/a64.raw" > "$T/core.bin"
cp "$T/core.bin" "$T/blob.bin"; truncate -s 8704 "$T/blob.bin"; cat "$T/og.bin" >> "$T/blob.bin"
if [ -n "$KEYS" ]; then (sleep 1; printf "$KEYS") | timeout "${2:-8}" qemu-system-aarch64 -M virt -m 512M -cpu cortex-a57 -display none -serial stdio -monitor none -kernel "$T/blob.bin" > "$T/ser.txt" 2>/dev/null || true
else
  timeout "${2:-8}" qemu-system-aarch64 -M virt -m 512M -cpu cortex-a57 -nographic -kernel "$T/blob.bin" -serial file:"$T/ser.txt" -monitor none 2>/dev/null || true
fi
cat "$T/ser.txt"; echo

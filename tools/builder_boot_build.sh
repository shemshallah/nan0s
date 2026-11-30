#!/bin/sh
# builder_boot_build.sh TOOL - wrap the tool-cache runner in a 32-bit
# multiboot ELF that enters long mode and calls the C supervisor at 0x300000.
#
# Usage: sh tools/builder_boot_build.sh nanpack|nansign
# Output: build/builder_boot/TOOL/builder.elf
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TOOL=${1:?usage: builder_boot_build.sh nanpack|nansign}
case "$TOOL" in nanpack|nansign|nhost) ;; *) echo "builder_boot: bad tool $TOOL" >&2; exit 2;; esac
C=build/tool_cache/$TOOL
B=build/builder_boot/$TOOL
[ -f "$C/tool.cache" ] || { echo "builder_boot: missing $C (run tool_cache_build)" >&2; exit 1; }
mkdir -p "$B" build/builder_blob
N=$(cat "$C/N")
M=$(cat "$C/mask_base")

clang --target=x86_64-none-elf -ffreestanding -fno-builtin -fno-stack-protector \
  -mno-red-zone -mno-sse -mno-mmx -mno-avx -O2 \
  -DN_TOOL="$N" -DMASK_BASE="$M" \
  -DCACHE_BASE="${CACHE_BASE:-0x8000000}" -DGUEST_SRC="${GUEST_SRC:-0x400000}" \
  -DMASKM_VALUE="${MASKM_VALUE:-0x1FFFFFF}" \
  -c src/tests/native64/builder.c -o "$B/builder.o"
ld.lld -m elf_x86_64 -T src/native64/builder_blob.ld -e builder_main \
  -o "$B/builder_blob.elf" "$B/builder.o"
llvm-objcopy -O binary "$B/builder_blob.elf" build/builder_blob/builder.bin
clang --target=i386-none-elf -c src/native64/builder_body.S -o "$B/body.o"
ld.lld -m elf_i386 -T src/native64/builder.ld -e _start -o "$B/builder.elf" "$B/body.o"
echo "builder_boot[$TOOL]: $N words, mask $M, elf $(wc -c < "$B/builder.elf") bytes"

#!/bin/sh
# source_sup_build.sh - build the single-boot S1-S4 source supervisor.
#
# It embeds a C supervisor that runs three preloaded native block caches in
# one x86-64 boot: nhost (S1), nanpack (S2), nansign (S3), then checks the
# signed manifest magic (S4).  The tool caches are pre-staged at fixed
# addresses by the gate.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C

NHOST=build/nhost_cache
NP=build/tool_cache/nanpack
NS=build/tool_cache/nansign
[ -f "$NHOST/nhost.cache" ] || { echo "source_sup: missing nhost cache" >&2; exit 1; }
[ -f "$NP/tool.cache" ] || { echo "source_sup: missing nanpack cache" >&2; exit 1; }
[ -f "$NS/tool.cache" ] || { echo "source_sup: missing nansign cache" >&2; exit 1; }
[ -f "$NP/tool.bin" ] || { echo "source_sup: missing nanpack guest" >&2; exit 1; }
[ -f "$NS/tool.bin" ] || { echo "source_sup: missing nansign guest" >&2; exit 1; }

NH_N=$(cat "$NHOST/count")
NH_MASK=$(cat "$NHOST/mask_base")
NP_N=$(cat "$NP/N")
NS_N=$(cat "$NS/N")
NP_MASK=$(printf '0x%X' $((0x8000000 + NP_N * 512)))
NS_MASK=$(printf '0x%X' $((0x9000000 + NS_N * 512)))
GOLD_LEN=$(wc -c < src/native/nan16_x86.nan)

T=build/source_sup
B=build/builder_blob
mkdir -p "$T" "$B"

awk '{
  line=$0; sub(/;.*/, "", line); gsub(/^[ \t]+|[ \t]+$/, "", line)
  n=split(line, a, "_")
  if (n==3 && length(a[1])==4 && length(a[2])==8 && length(a[3])==4)
    printf "%s%s%s%s%s%s%s%s", \
      substr(a[3],3,2), substr(a[3],1,2), \
      substr(a[2],7,2), substr(a[2],5,2), substr(a[2],3,2), substr(a[2],1,2), \
      substr(a[1],3,2), substr(a[1],1,2)
}' "$NHOST/nhost.nan" | xxd -r -p > "$T/nhost.bin"
[ -s "$T/nhost.bin" ] || { echo "source_sup: empty nhost guest" >&2; exit 1; }

clang --target=x86_64-none-elf -ffreestanding -fno-builtin -fno-stack-protector \
  -mno-red-zone -mno-sse -mno-mmx -mno-avx -O2 \
  -DSUPERVISOR \
  -DNHOST_CACHE=0x2000000 -DNHOST_MASKS="$NH_MASK" \
  -DNHOST_N="$NH_N" -DNHOST_GUEST=0x10000000 \
  -DNANPACK_CACHE=0x8000000 -DNANPACK_MASKS="$NP_MASK" \
  -DNANPACK_N="$NP_N" -DNANPACK_GUEST=0x10010000 \
  -DNANSIGN_CACHE=0x9000000 -DNANSIGN_MASKS="$NS_MASK" \
  -DNANSIGN_N="$NS_N" -DNANSIGN_GUEST=0x10020000 \
  -DGOLD_LEN="$GOLD_LEN" -DNPK_GUEST_LBA="${NPK_GUEST_LBA:-4096}" \
  -c src/tests/native64/builder.c -o "$T/sup.o"
ld.lld -m elf_x86_64 -T src/native64/builder_blob.ld -e builder_main \
  -o "$T/sup_blob.elf" "$T/sup.o"
llvm-objcopy -O binary "$T/sup_blob.elf" "$B/builder.bin"

clang --target=i386-none-elf -c src/native64/builder_body.S -o "$T/body.o"
ld.lld -m elf_i386 -T src/native64/builder.ld -e _start -o "$T/supervisor.elf" "$T/body.o"

printf '%s\n' "$NH_N" "$NH_MASK" "$NP_N" "$NP_MASK" "$NS_N" "$NS_MASK" "$GOLD_LEN" > "$T/params"
echo "source_sup: nhost $NH_N ($NH_MASK), nanpack $NP_N ($NP_MASK), nansign $NS_N ($NS_MASK), gold $GOLD_LEN, elf $(wc -c < "$T/supervisor.elf") bytes"

#!/bin/sh
# tool_cache_build.sh TOOL - native x86-64 cache for nanpack/nansign.
#
# Usage: sh tools/tool_cache_build.sh nanpack|nansign
# Output: build/tool_cache/TOOL/{tool.cache,tool.masks,tool_cache.elf,
#         tool.bin,N,mask_base}
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TOOL=${1:?usage: tool_cache_build.sh nanpack|nansign}
case "$TOOL" in nanpack|nansign) ;; *) echo "tool_cache: bad tool $TOOL" >&2; exit 2;; esac
T=build/tool_cache/$TOOL
NAN_CLI=${NAN_CLI:-aarch64/android/nan_cli}
FORCE=${2:-}
mkdir -p "$T"

KEY=$(cat "src/tools/$TOOL.nan" src/prog/tool_cache.nas \
         src/translate/x64_block.nas src/translate/x86_64.nas \
         src/translate/abi64.nas src/native64/cache_body.S \
         src/native64/cache.ld tools/tool_cache_build.sh |
      sha256sum | awk '{print $1}')
if [ "$FORCE" != "--force" ] && [ -f "$T/key" ] && [ "$(cat "$T/key")" = "$KEY" ] &&
   [ -f "$T/tool.cache" ] && [ -f "$T/tool.masks" ] && [ -f "$T/tool_cache.elf" ] &&
   [ -f "$T/cache.sha256" ] && (cd "$T" && sha256sum -c cache.sha256 >/dev/null 2>&1); then
  echo "tool_cache[$TOOL]: up to date"
  exit 0
fi

[ -x "$NAN_CLI" ] || { echo "tool_cache: missing $NAN_CLI" >&2; exit 1; }
command -v clang >/dev/null 2>&1 || { echo "tool_cache: clang required" >&2; exit 1; }
command -v ld.lld >/dev/null 2>&1 || { echo "tool_cache: ld.lld required" >&2; exit 1; }

grep -E '^[0-9A-Fa-f]{4}_[0-9A-Fa-f]{8}_[0-9A-Fa-f]{4}' "src/tools/$TOOL.nan" |
  sed 's/[[:space:]].*//' | awk '{print ".raw "$0}' > "$T/tool_words.nas"
N=$(grep -c '^\.raw ' "$T/tool_words.nas")
[ "$N" -gt 0 ] || { echo "tool_cache: empty words" >&2; exit 1; }

sed "s/@CACHE_N@/$N/" src/prog/tool_cache.nas > "$T/gen.nas"
X64_R=32768 X64_XPC=32980 X64_FLAGM=32832 X64_MASK=32960 \
X64_HALT=32984 X64_TRAP=32988 X64_V=8192 \
  sh tools/nasm0_nan.sh -v CMD=emit "$T/gen.nas" > "$T/gen.nan"

timeout 600 "$NAN_CLI" --img "$T/gen.nan" --mem 64 --steps 500000000 --serial \
  --dump-bytes "0x100000:$((N * 512)):$T/tool.cache" > "$T/gen.out1" 2>"$T/gen.err1" || true
timeout 600 "$NAN_CLI" --img "$T/gen.nan" --mem 64 --steps 500000000 --serial \
  --dump-bytes "0x300000:$N:$T/tool.masks" > "$T/gen.out2" 2>"$T/gen.err2" || true
[ "$(head -c 1 "$T/gen.out1")" = "Y" ] ||
  { echo "tool_cache[$TOOL]: code translate failed" >&2; head -c 200 "$T/gen.out1" >&2; exit 1; }
[ "$(head -c 1 "$T/gen.out2")" = "Y" ] ||
  { echo "tool_cache[$TOOL]: mask translate failed" >&2; head -c 200 "$T/gen.out2" >&2; exit 1; }
[ "$(wc -c < "$T/tool.cache")" -eq "$((N * 512))" ] ||
  { echo "tool_cache[$TOOL]: bad cache size" >&2; exit 1; }
[ "$(wc -c < "$T/tool.masks")" -eq "$N" ] ||
  { echo "tool_cache[$TOOL]: bad mask size" >&2; exit 1; }

MASK_BASE=$(printf '0x%X' $((0x8000000 + N * 512)))
sed -e "s/^\.equ CACHE_BASE,.*/.equ CACHE_BASE, 0x8000000/" \
    -e "s/^\.equ CACHE_N,.*/.equ CACHE_N, $N/" \
    -e "s/^\.equ MASK_BASE,.*/.equ MASK_BASE, $MASK_BASE/" \
    -e "s/movl \$0x1FFFFF, 0x80C0/movl \$0x1FFFFFF, 0x80C0/" \
    src/native64/cache_body.S > "$T/cache_body.S"
clang --target=i386-none-elf -c "$T/cache_body.S" -o "$T/cache.o"
ld.lld -m elf_i386 -T src/native64/cache.ld -o "$T/tool_cache.elf" "$T/cache.o"
# Tool guest binary for QEMU loader (8 bytes/word).
awk '{
  line=$0; sub(/;.*/, "", line); gsub(/^[ \t]+|[ \t]+$/, "", line)
  n=split(line, a, "_")
  if (n==3 && length(a[1])==4 && length(a[2])==8 && length(a[3])==4)
    printf "%s%s%s%s%s%s%s%s", \
      substr(a[3],3,2), substr(a[3],1,2), \
      substr(a[2],7,2), substr(a[2],5,2), substr(a[2],3,2), substr(a[2],1,2), \
      substr(a[1],3,2), substr(a[1],1,2)
}' "src/tools/$TOOL.nan" | xxd -r -p > "$T/tool.bin"
printf '%s\n' "$N" > "$T/N"
printf '%s\n' "$MASK_BASE" > "$T/mask_base"
printf '%s\n' "$KEY" > "$T/key"
(cd "$T" && sha256sum tool.cache tool.masks tool_cache.elf tool.bin > cache.sha256)
echo "tool_cache[$TOOL]: $N words, code $(wc -c < "$T/tool.cache") bytes, masks $MASK_BASE"

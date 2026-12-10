#!/bin/sh
# nhost_cache_build.sh - translate nhost's compiled word image into native blocks.
#
# The translator is the same NaN x64_block backend used by the nasm1 cache.
# nhost needs the byte and word port ops (OUTB/INB/INW/OUTW) that its ATA
# driver uses; x64_block now emits those directly.  The cache is a pure
# function of the nhost word image and translator sources.
set -e
cd "$(dirname "$0")/.."
export LC_ALL=C

T=build/nhost_cache
NAN_CLI=${NAN_CLI:-aarch64/android/nan_cli}
FORCE=${1:-}
mkdir -p "$T"

KEY=$(cat src/prog/nhost.nas src/prog/nasm0.nas src/prog/nasm.nas \
          src/prog/nasm0_tables.nas src/prog/nhost_cache.nas \
          src/translate/x64_block.nas src/translate/x86_64.nas \
          src/translate/abi64.nas src/native64/cache_body.S \
          src/native64/cache.ld tools/nmk.awk tools/nhost_cache_build.sh |
      sha256sum | { read h _; printf '%s\n' "$h"; })
if [ "$FORCE" != "--force" ] && [ -f "$T/key" ] && [ "$(cat "$T/key")" = "$KEY" ] &&
   [ -f "$T/nhost.cache" ] && [ -f "$T/nhost.masks" ] && [ -f "$T/nhost_cache.elf" ] &&
   [ -f "$T/cache.sha256" ] &&
   (cd "$T" && sha256sum -c cache.sha256 >/dev/null 2>&1); then
  echo "nhost_cache: up to date $KEY"
  exit 0
fi

[ -x "$NAN_CLI" ] || { echo "nhost_cache: missing $NAN_CLI" >&2; exit 1; }
command -v clang >/dev/null 2>&1 || { echo "nhost_cache: clang required" >&2; exit 1; }
command -v ld.lld >/dev/null 2>&1 || { echo "nhost_cache: ld.lld required" >&2; exit 1; }

echo "nhost_cache: building $KEY"
sh tools/nasm0_nan.sh -v CMD=emit src/prog/nhost.nas > "$T/nhost.nan"
grep -E '^[0-9A-Fa-f]{4}_[0-9A-Fa-f]{8}_[0-9A-Fa-f]{4}' "$T/nhost.nan" |
  sed 's/[[:space:]].*//; s/^/.raw /' > "$T/nhost_words.nas"
N=$(grep -c '^\.raw ' "$T/nhost_words.nas")
[ "$N" -gt 0 ] || { echo "nhost_cache: empty word table" >&2; exit 1; }
[ "$N" -le 65535 ] || { echo "nhost_cache: word count $N exceeds MOVI" >&2; exit 1; }

sed "s/@CACHE_N@/$N/" src/prog/nhost_cache.nas > "$T/gen.nas"
# The generated cache body carries `.raw` word lines; the native emitter's
# front end rewrites them to `.wraw class,payload`, so this stage uses the
# same NaN-native assembler as every other build.
X64_R=32768 X64_XPC=32980 X64_FLAGM=32832 X64_MASK=32960 \
X64_HALT=32984 X64_TRAP=32988 X64_V=8192 \
  sh tools/nasm0_nan.sh -v CMD=emit "$T/gen.nas" > "$T/gen.nan"

timeout 600 "$NAN_CLI" --img "$T/gen.nan" --mem 64 --steps 500000000 --serial \
  --dump-bytes "0x100000:$((N * 512)):$T/nhost.cache" > "$T/gen.out1" 2>"$T/gen.err1" || true
timeout 600 "$NAN_CLI" --img "$T/gen.nan" --mem 64 --steps 500000000 --serial \
  --dump-bytes "0x400000:$N:$T/nhost.masks" > "$T/gen.out2" 2>"$T/gen.err2" || true
[ "$(head -c 1 "$T/gen.out1")" = "Y" ] || {
  echo "nhost_cache: translator code run failed" >&2
  head -c 200 "$T/gen.out1" >&2
  exit 1
}
[ "$(head -c 1 "$T/gen.out2")" = "Y" ] || {
  echo "nhost_cache: translator mask run failed" >&2
  head -c 200 "$T/gen.out2" >&2
  exit 1
}
[ "$(wc -c < "$T/nhost.cache")" -eq "$((N * 512))" ] ||
  { echo "nhost_cache: bad code size" >&2; exit 1; }
[ "$(wc -c < "$T/nhost.masks")" -eq "$N" ] ||
  { echo "nhost_cache: bad mask size" >&2; exit 1; }

MASK_BASE=$(printf '0x%X' $((0x2000000 + N * 512)))
sed -e "s/^\.equ CACHE_N,.*/.equ CACHE_N, $N/" \
    -e "s/^\.equ MASK_BASE,.*/.equ MASK_BASE, $MASK_BASE/" \
    src/native64/cache_body.S > "$T/cache_body.S"
clang --target=i386-none-elf -c "$T/cache_body.S" -o "$T/cache.o"
ld.lld -m elf_i386 -T src/native64/cache.ld -o "$T/nhost_cache.elf" "$T/cache.o"
printf '%s\n' "$MASK_BASE" > "$T/mask_base"
printf '%s\n' "$N" > "$T/count"
printf '%s\n' "$KEY" > "$T/key"
(cd "$T" && sha256sum nhost.cache nhost.masks nhost_cache.elf > cache.sha256)
echo "nhost_cache: $N words, code $(wc -c < "$T/nhost.cache") bytes, masks $N bytes, $MASK_BASE"

#!/bin/sh
# nhost_cache_run.sh - run nhost from cached native blocks.
# Usage: nhost_cache_run.sh MAIN OUT
#
# The dispatcher is the same 64-bit multiboot stub used by the nasm1 build
# cache.  The nhost word image is loaded at 0x200000, its translated blocks
# at 0x2000000, and the source bundle is placed at LBA 2048 on the IDE disk.
set -e
cd "$(dirname "$0")/.."
export LC_ALL=C

MAIN=${1:-src/prog/nhost.nas}
OUT=${2:?usage: nhost_cache_run.sh MAIN OUT}
T=build/nhost_cache/run.$$
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

sh tools/nhost_cache_build.sh >/dev/null
C=build/nhost_cache
[ -f "$C/nhost_cache.elf" ] || { echo "nhost_cache: missing dispatcher" >&2; exit 1; }
(cd "$C" && sha256sum -c cache.sha256 >/dev/null 2>&1) ||
  { echo "nhost_cache: cache hash mismatch" >&2; exit 1; }
MASK_BASE=$(cat "$C/mask_base")

# Flat ;@MAIN/;@FILE bundle, sector padded, at LBA 2048.
sh tools/nhost_bundle_sh.sh "$MAIN" > "$T/bundle"
sz=$(wc -c < "$T/bundle"); rem=$((sz % 512))
if [ "$rem" -ne 0 ]; then
  sh tools/dd_nan.sh if=/dev/zero of="$T/pad" bs=1 count=$((512 - rem)) status=none
  cat "$T/pad" >> "$T/bundle"
fi
truncate -s $((2048 * 512)) "$T/disk.img"
cat "$T/bundle" >> "$T/disk.img"
end=$(wc -c < "$T/disk.img")
size=$(( (end + 1048575) / 1048576 * 1048576 ))
[ "$size" -ge 8388608 ] || size=8388608
truncate -s "$size" "$T/disk.img"

# nhost's compiled word image as an 8-byte-per-word guest binary at 0x200000.
awk '{
  line=$0; sub(/;.*/, "", line); gsub(/^[ \t]+|[ \t]+$/, "", line)
  n=split(line, a, "_")
  if (n==3 && length(a[1])==4 && length(a[2])==8 && length(a[3])==4)
    printf "%s%s%s%s%s%s%s%s", \
      substr(a[3],3,2), substr(a[3],1,2), \
      substr(a[2],7,2), substr(a[2],5,2), substr(a[2],3,2), substr(a[2],1,2), \
      substr(a[1],3,2), substr(a[1],1,2)
}' "$C/nhost.nan" | xxd -r -p > "$T/guest.bin"
[ -s "$T/guest.bin" ] || { echo "nhost_cache: empty guest" >&2; exit 1; }

set +e
timeout "${NHOST_CACHE_LIMIT:-300}" qemu-system-x86_64 \
  -m "${NHOST_CACHE_MEM:-128}" -kernel "$C/nhost_cache.elf" \
  -display none -serial "file:$T/ser" \
  -device isa-debug-exit,iobase=0xf4,iosize=0x04 -no-reboot \
  -device loader,file="$T/guest.bin",addr=0x200000,force-raw=on \
  -device loader,file="$C/nhost.cache",addr=0x2000000,force-raw=on \
  -device loader,file="$C/nhost.masks",addr="$MASK_BASE",force-raw=on \
  -drive format=raw,if=ide,index=0,file="$T/disk.img" \
  >/dev/null 2>"$T/qemu.err"
rc=$?
set -e
cp "$T/ser" "$OUT" 2>/dev/null || true
if [ "$rc" -ne 33 ]; then
  echo "nhost_cache: dispatcher failed rc=$rc (want 33)" >&2
  head -c 200 "$T/ser" 2>/dev/null | cat -v >&2 || true
  cat "$T/qemu.err" >&2 || true
  exit 1
fi

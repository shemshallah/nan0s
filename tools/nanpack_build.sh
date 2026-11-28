#!/bin/sh
# nanpack_build.sh - pack the product image body with the raw-NaN packer.
#
# Usage: sh tools/nanpack_build.sh OUT [GUEST] [GOLD]
#
# The body is boot 512 + kernel 64 KiB + 8*LMAX guest bytes, exactly the
# bytes tools/mkimg.awk emits.  The packer itself runs on the native NaN16
# core; the only host work here is staging the text bundle on the input disk
# (the nanfs image builder will absorb that in the next hermetic step).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
[ $# -ge 1 ] || { echo "usage: nanpack_build.sh OUT [GUEST] [GOLD]" >&2; exit 2; }
OUT=$1
GUEST=${2:-src/nan/nixsched.nan}
GOLD=${3:-src/native/nan16_x86.nan}
QEMU=${QEMU:-qemu-system-i386}
command -v "$QEMU" >/dev/null 2>&1 || {
  echo "nanpack_build: $QEMU is required" >&2; exit 1; }
[ -f "$GUEST" ] || { echo "nanpack_build: missing $GUEST" >&2; exit 1; }
[ -f "$GOLD" ] || { echo "nanpack_build: missing $GOLD" >&2; exit 1; }
[ -f src/tools/nanpack.nan ] || {
  echo "nanpack_build: missing bootstrap src/tools/nanpack.nan" >&2; exit 1; }

# Source-keyed body cache: the packed body is a pure function of the GOLD,
# the guest text and the native packer.  The cache only skips the QEMU run;
# the producer remains the raw-NaN packer and the gate re-proves it.
body_key() {
  {
    printf 'nanpack-v1\n'
    cat "$GOLD"
    printf '\n--guest--\n'
    cat "$GUEST"
    printf '\n--packer--\n'
    cat src/tools/nanpack.nan
  } | sha256sum | awk '{print $1}'
}
CACHE=${NANPACK_CACHE:-build/nhost/nan0s.body}
KEY=$(body_key)
if [ "${NANPACK_NOCACHE:-0}" != 1 ] && [ -s "$CACHE" ] && \
   [ "$(cat "$CACHE.key" 2>/dev/null)" = "$KEY" ]; then
  mkdir -p "$(dirname "$OUT")"
  cp "$CACHE" "$OUT"
  echo "nanpack_build: $OUT (cached native body, $(wc -c < "$OUT") bytes)"
  exit 0
fi

T="$TMPDIR/nanpack_build.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

# Bootstrap bootable image: the proven core + the committed packer guest.
# This is the only use of the host packer in the product body path; it builds
# the tool that then packs the product.  The gate checks the final body
# byte-for-byte against mkimg for the same GOLD/guest text.
NAN0S_IMG="$T/boot.img" NAN0S_GUEST="$PWD/src/tools/nanpack.nan" \
  TMPDIR="$T/mk" sh tools/mkall.sh > "$T/boot.log" 2> "$T/boot.err" ||
  { echo "nanpack_build: bootstrap image failed" >&2; cat "$T/boot.err" >&2; exit 1; }

# Stage the packer input disk.
#   LBA 1000  header: NPK1 <gold_lba> <gold_bytes> <guest_lba> <guest_bytes>
#   LBA 1001  GOLD hex text, padded to a sector
#   then      guest word text
gz=$(wc -c < "$GOLD")
gs=$(wc -c < "$GUEST")
gold_pad=$(( (gz + 511) / 512 * 512 ))
glba=1001
gslba=$(( glba + gold_pad / 512 ))
cp "$T/boot.img" "$T/input.img"
truncate -s 512000 "$T/input.img" 2>/dev/null ||
  dd if=/dev/zero of="$T/input.img" bs=1 count=0 seek=512000 status=none
printf 'NPK1 %d %d %d %d\n' "$glba" "$gz" "$gslba" "$gs" > "$T/hdr"
truncate -s 512 "$T/hdr"
cp "$GOLD" "$T/gold.pad"
truncate -s "$gold_pad" "$T/gold.pad"
cat "$T/hdr" "$T/gold.pad" "$GUEST" >> "$T/input.img"
insz=$(( 512000 + 512 + gold_pad + gs ))
insz=$(( (insz + 1048575) / 1048576 * 1048576 + 1048576 ))
truncate -s "$insz" "$T/input.img"

# The core boots from the floppy and reads the full guest from IDE LBA 129.
truncate -s 1474560 "$T/floppy.img"
dd if="$T/input.img" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none

# Guest body upper bound: 66048 + 8*LMAX, padded to a sector.
body=$(( 66048 + gs / 4 * 8 ))
body=$(( (body + 511) / 512 * 512 ))
outsz=$(( body + 1048576 ))
truncate -s "$outsz" "$T/out.img"

rm -f "$T/serial.txt"
"$QEMU" -m 128 \
  -drive format=raw,if=floppy,file="$T/floppy.img" \
  -drive format=raw,if=ide,index=0,file="$T/input.img" \
  -drive format=raw,if=ide,index=1,file="$T/out.img" \
  -boot a -display none -serial file:"$T/serial.txt" -no-reboot \
  >/dev/null 2> "$T/q.err" &
qp=$!
found=0
start=$(date +%s)
while kill -0 "$qp" 2>/dev/null; do
  if grep -aq ';END' "$T/serial.txt" 2>/dev/null; then found=1; break; fi
  now=$(date +%s)
  [ $((now - start)) -lt 1800 ] || break
  sleep 1
done
kill "$qp" 2>/dev/null || true
wait "$qp" 2>/dev/null || true
[ "$found" -eq 1 ] || {
  echo "nanpack_build: native packer did not finish" >&2
  tail -c 200 "$T/serial.txt" 2>/dev/null | cat -v >&2 || true
  exit 1; }
grep -aq ';PKERR' "$T/serial.txt" && {
  echo "nanpack_build: packer reported an ATA error" >&2; exit 1; }

LMAX=$(od -An -tu4 -j504 -N4 "$T/out.img" | tr -d ' \n')
case "$LMAX" in ''|*[!0-9]*) echo "nanpack_build: bad LMAX" >&2; exit 1;; esac
[ "$LMAX" -gt 0 ] || { echo "nanpack_build: zero LMAX" >&2; exit 1; }
fsz=$(( 66048 + LMAX * 8 ))
fsz=$(( (fsz + 511) / 512 * 512 ))
truncate -s "$fsz" "$T/out.img"
mkdir -p "$(dirname "$OUT")"
cp "$T/out.img" "$OUT"
if [ "${NANPACK_NOCACHE:-0}" != 1 ]; then
  mkdir -p "$(dirname "$CACHE")"
  cp "$OUT" "$CACHE"
  printf '%s\n' "$KEY" > "$CACHE.key"
fi
echo "nanpack_build: $OUT ($fsz bytes, LMAX $LMAX; native core)"

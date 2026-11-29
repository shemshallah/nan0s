#!/bin/sh
# nansign_build.sh - sign a packed image with the raw-NaN signer.
#
# Usage: sh tools/nansign_build.sh IMAGE [SEEDFILE]
#
# The body (boot + kernel + guest) is hashed on the native core through the
# 0x4E16 SHA-256 service; the manifest, Winternitz-4 signature and anchor are
# written by src/tools/nansign.nas.  SEEDFILE is the 32-byte offline master
# seed in hex (default build/ots/master.hex); it is staged on a separate key
# disk and never enters the image.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
[ $# -ge 1 ] || { echo "usage: nansign_build.sh IMAGE [SEEDFILE]" >&2; exit 2; }
IMG=$1
SEED=${2:-build/ots/master.hex}
SIGNER=src/tools/nansign.img
QEMU=${QEMU:-qemu-system-i386}
command -v "$QEMU" >/dev/null 2>&1 || {
  echo "nansign_build: $QEMU is required" >&2; exit 1; }
[ -f "$IMG" ] || { echo "nansign_build: missing $IMG" >&2; exit 1; }
[ -f "$SIGNER" ] || { echo "nansign_build: missing $SIGNER" >&2; exit 1; }
if [ ! -f "$SEED" ]; then
  if [ -f tools/ots_dev_seed.hex ]; then
    SEED=tools/ots_dev_seed.hex
  else
    echo "nansign_build: missing $SEED" >&2; exit 1
  fi
fi
M=$(tr -d ' \r\n' < "$SEED")
case "$M" in ''|*[!0-9a-fA-F]*) echo "nansign_build: seed is not hex" >&2; exit 1;; esac
[ "${#M}" -eq 64 ] || { echo "nansign_build: seed must be 32 bytes" >&2; exit 1; }

T="$TMPDIR/nansign_build.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

truncate -s 1474560 "$T/floppy.img"
dd if="$SIGNER" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none
cp "$IMG" "$T/target.img"
{ printf 'NSK1'; printf '%s' "$M" | xxd -r -p; } > "$T/key.img"
truncate -s 512 "$T/key.img"

rm -f "$T/serial.txt"
"$QEMU" -m 128 \
  -drive format=raw,if=floppy,file="$T/floppy.img" \
  -drive format=raw,if=ide,index=0,file="$SIGNER" \
  -drive format=raw,if=ide,index=1,file="$T/target.img" \
  -drive format=raw,if=ide,index=2,file="$T/key.img" \
  -boot a -display none -serial file:"$T/serial.txt" -no-reboot \
  >/dev/null 2> "$T/q.err" &
qp=$!
found=0
start=$(date +%s)
while kill -0 "$qp" 2>/dev/null; do
  if grep -aq ';SIGNED' "$T/serial.txt" 2>/dev/null; then found=1; break; fi
  if grep -aq ';NOKEY' "$T/serial.txt" 2>/dev/null; then break; fi
  now=$(date +%s)
  [ $((now - start)) -lt 300 ] || break
  sleep 1
done
kill "$qp" 2>/dev/null || true
wait "$qp" 2>/dev/null || true
grep -aq ';NOKEY' "$T/serial.txt" 2>/dev/null && {
  echo "nansign_build: signer rejected the key disk" >&2; exit 1; }
[ "$found" -eq 1 ] || {
  echo "nansign_build: native signer did not finish" >&2
  tail -c 200 "$T/serial.txt" 2>/dev/null | cat -v >&2 || true
  exit 1; }
cp "$T/target.img" "$IMG"
echo "nansign_build: $IMG signed natively (manifest + Winternitz-4)"

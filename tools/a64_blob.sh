#!/bin/sh
# a64_blob.sh - build the A64 boot blob: native core padded to 0x80000
# (Linux arm64 TEXT_OFFSET) followed by the product guest words taken from the
# signed image, plus a NANMAN1 manifest sector at +0x900000 holding the
# guest length and SHA-256 (the core verifies it before copying the guest).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
IMG=${NANIX_IMG:-docs/native64/system64.img}
OUT=${1:-build/a64/blob.bin}
mkdir -p "$(dirname "$OUT")"
[ -f "$IMG" ] || { echo "a64_blob: missing $IMG" >&2; exit 1; }
T="${NANIX_TMP:-$PWD/tmp}/a64_blob.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
# assemble the core with the NaN-native A64 assembler
sh tools/nasm0_nan.sh -v CMD=emit src/prog/a64asm.nas > "$T/a64asm.nan" 2>/dev/null ||
  { echo "a64_blob: a64asm emit failed" >&2; exit 1; }
./aarch64/android/nan_cli --img "$T/a64asm.nan" --mem 64 \
  --load-bytes 0x80000:src/native/kan16_a64.xa64 --steps 50000000 --serial > "$T/core.raw" 2>/dev/null
head -c 1 "$T/core.raw" | grep -q Y || { echo "a64_blob: core assembly failed" >&2; exit 1; }
tail -n +2 "$T/core.raw" > "$T/core.bin"
LMAX=$(od -An -tu4 -j504 -N4 "$IMG" | tr -d ' \n')
case $LMAX in ''|*[!0-9]*) echo "a64_blob: bad LMAX" >&2; exit 1 ;; esac
N=$((LMAX * 8))
{ cat "$T/core.bin"; cat /dev/zero; } | head -c 524288 > "$T/blob.bin"
tail -c +66049 "$IMG" | head -c "$N" > "$T/guest.bin"
cat "$T/guest.bin" >> "$T/blob.bin"
le32() { printf '%08x' "$1" | sed 's/\(..\)\(..\)\(..\)\(..\)/\4\3\2\1/' | xxd -r -p; }
sha256sum "$T/guest.bin" | cut -d' ' -f1 | xxd -r -p > "$T/sha.bin"
truncate -s 9437184 "$T/blob.bin"
{ printf 'NANMAN1\000'; le32 1; le32 "$N"; cat "$T/sha.bin"; head -c 464 /dev/zero; } >> "$T/blob.bin"
mv "$T/blob.bin" "$OUT"
wc -c "$OUT"

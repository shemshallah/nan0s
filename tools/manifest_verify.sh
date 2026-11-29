#!/bin/sh
# manifest_verify.sh - independent host verification of a signed NaN/0S image.
#
# Usage: sh tools/manifest_verify.sh IMAGE
#
# Verifies the F16b manifest layout, the boot/kernel/guest SHA-256 region
# digests, the manifest root, the Winternitz-4 OTS over the root, the HMAC tag
# and the 512-byte anchor.  It does not run the image and does not use the
# signing seed.  Works for i386 and x64 bodies; the x64 core currently does not
# enforce this in-core (F27).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
[ $# -eq 1 ] || { echo "usage: manifest_verify.sh IMAGE" >&2; exit 2; }
IMG=$1
[ -f "$IMG" ] || { echo "manifest_verify: missing $IMG" >&2; exit 1; }
T="${TMPDIR:-$PWD/tmp}/manifest_verify.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

MANOFF=61440; MANSZ=4096; ANCHOROFF=65536
KERNOFF=512; KERNSZ=60928; GUESTOFF=66048
KIPAD=78577806651b7007001b585b57585f505345421b54435f5a521b5d534f1b06073636363636363636363636363636363636363636363636363636363636363636
KOPAD=123d126c0f711a6d6a7132313d32353a392f28713e2935303871373925716c6d5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c

fail() { echo "manifest_verify: FAIL: $*" >&2; exit 1; }
hex() { dd if="$1" bs=1 skip="$2" count="$3" status=none | xxd -p -c 999 | tr -d '\n'; }
sha() { sha256sum "$1" | awk '{print $1}'; }

dd if="$IMG" of="$T/man.bin" bs=1 skip="$MANOFF" count="$MANSZ" status=none
dd if="$IMG" of="$T/anchor.bin" bs=1 skip="$ANCHOROFF" count=512 status=none
[ "$(hex "$T/man.bin" 0 4)" = "4e4d414e" ] || fail "bad manifest magic"
[ "$(od -An -tu4 -j4 -N4 "$T/man.bin" | tr -d ' ')" -eq 2 ] || fail "bad version"
[ "$(od -An -tu4 -j12 -N4 "$T/man.bin" | tr -d ' ')" -eq 3 ] || fail "bad flags"
[ "$(od -An -tu4 -j16 -N4 "$T/man.bin" | tr -d ' ')" -eq 3 ] || fail "bad region count"
[ "$(od -An -tu4 -j24 -N4 "$T/man.bin" | tr -d ' ')" -eq 296 ] || fail "bad root offset"
[ "$(od -An -tu4 -j28 -N4 "$T/man.bin" | tr -d ' ')" -eq 328 ] || fail "bad tag offset"
[ "$(od -An -tu4 -j32 -N4 "$T/man.bin" | tr -d ' ')" -eq 1 ] || fail "bad OTS algo"
[ "$(od -An -tu4 -j36 -N4 "$T/man.bin" | tr -d ' ')" -eq 4 ] || fail "bad OTS w"
[ "$(od -An -tu4 -j40 -N4 "$T/man.bin" | tr -d ' ')" -eq 67 ] || fail "bad OTS units"
[ "$(od -An -tu4 -j44 -N4 "$T/man.bin" | tr -d ' ')" -eq 512 ] || fail "bad sig offset"
[ "$(od -An -tu4 -j48 -N4 "$T/man.bin" | tr -d ' ')" -eq 2144 ] || fail "bad sig bytes"

LMAX=$(od -An -tu4 -j504 -N4 "$IMG" | tr -d ' ')
case "$LMAX" in ''|*[!0-9]*) fail "bad LMAX" ;; esac
[ "$LMAX" -gt 0 ] || fail "zero LMAX"
GSZ=$((LMAX * 8))
[ $((GUESTOFF + GSZ)) -le "$(wc -c < "$IMG")" ] || fail "guest does not fit image"
HB=$(dd if="$IMG" bs=1 skip=0 count=512 status=none | sha256sum | awk '{print $1}')
HK=$(dd if="$IMG" bs=1 skip="$KERNOFF" count="$KERNSZ" status=none | sha256sum | awk '{print $1}')
HG=$(dd if="$IMG" bs=1 skip="$GUESTOFF" count="$GSZ" status=none | sha256sum | awk '{print $1}')
[ "$HB" = "$(hex "$T/man.bin" $((0x40 + 24)) 32)" ] || fail "boot digest"
[ "$HK" = "$(hex "$T/man.bin" $((0x78 + 24)) 32)" ] || fail "kernel digest"
[ "$HG" = "$(hex "$T/man.bin" $((0xB0 + 24)) 32)" ] || fail "guest digest"

ROOT=$(dd if="$T/man.bin" bs=1 count=232 status=none | sha256sum | awk '{print $1}')
[ "$ROOT" = "$(hex "$T/man.bin" 296 32)" ] || fail "root"
KID=$(hex "$T/man.bin" 232 16)
PUB=$(hex "$T/man.bin" 248 32)
SIG=$(hex "$T/man.bin" 512 2144)
[ "${#KID}" -eq 32 ] || fail "key id length"
[ "${#PUB}" -eq 64 ] || fail "public key length"
[ "${#SIG}" -eq 4288 ] || fail "signature length"
[ "$KID" = "$(printf '%s' "$PUB" | cut -c1-32)" ] || fail "key id != pub prefix"
[ "$(hex "$T/anchor.bin" 0 8)" = "4f54534130303031" ] || fail "anchor magic"
[ "$(hex "$T/anchor.bin" 8 16)" = "$KID" ] || fail "anchor key id"
[ "$(hex "$T/anchor.bin" 24 32)" = "$PUB" ] || fail "anchor public key"
printf '%s\n' "$SIG" > "$T/sig.hex"
gawk -f tools/ots.awk -v CMD=verify -v ROOT="$ROOT" \
  -v SIGFILE="$T/sig.hex" -v PUB="$PUB" >/dev/null || fail "OTS verification"

hexbin() { gawk -v H="$1" -v N="$2" 'BEGIN {
  for (i = 1; i <= N; i++) printf "%c", strtonum("0x" substr(H, 2*i-1, 2))
}'; }
{ hexbin "$KIPAD" 64; hexbin "$ROOT" 32; } > "$T/in.bin"
INNER=$(sha256sum "$T/in.bin" | awk '{print $1}')
{ hexbin "$KOPAD" 64; hexbin "$INNER" 32; } > "$T/out.bin"
TAG=$(sha256sum "$T/out.bin" | awk '{print $1}')
[ "$TAG" = "$(hex "$T/man.bin" 328 32)" ] || fail "HMAC tag"
echo "manifest_verify: OK boot $(printf '%s' "$HB" | cut -c1-16) kernel $(printf '%s' "$HK" | cut -c1-16) guest $(printf '%s' "$HG" | cut -c1-16) LMAX $LMAX"

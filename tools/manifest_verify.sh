#!/bin/sh
# manifest_verify.sh - independent host verification of a signed NaN/0S image.
#
# Usage: sh tools/manifest_verify.sh IMAGE
#
# Verifies the F16b manifest layout, the boot/kernel/guest SHA-256 region
# digests, the manifest root, the Winternitz-4 OTS over the root, the HMAC tag
# and the 512-byte anchor.  It does not run the image and does not use the
# signing seed.  Works for i386 and x64 bodies; both native cores enforce the
# same manifest in-core.
#
# All byte slicing and hex codec work is NaN-native (dd_nan, hexbin_nan),
# and OTS verification runs in src/nan/ots_verify_run.nan.  No gawk/xxd/dd.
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
slice() { # SRC SKIP COUNT DST
  sh tools/dd_nan.sh if="$1" of="$4" bs=1 skip="$2" count="$3" status=none
}
hex() { # FILE SKIP COUNT
  slice "$1" "$2" "$3" "$T/field.bin"
  od -An -tx1 -v "$T/field.bin" | tr -d ' \n'
}
sha() { # FILE
  h=$(sha256sum "$1")
  printf '%s\n' "${h%% *}"
}

slice "$IMG" "$MANOFF" "$MANSZ" "$T/man.bin"
slice "$IMG" "$ANCHOROFF" 512 "$T/anchor.bin"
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
slice "$IMG" 0 512 "$T/boot.bin"
HB=$(sha "$T/boot.bin")
slice "$IMG" "$KERNOFF" "$KERNSZ" "$T/kern.bin"
HK=$(sha "$T/kern.bin")
slice "$IMG" "$GUESTOFF" "$GSZ" "$T/guest.bin"
HG=$(sha "$T/guest.bin")
[ "$HB" = "$(hex "$T/man.bin" $((0x40 + 24)) 32)" ] || fail "boot digest"
[ "$HK" = "$(hex "$T/man.bin" $((0x78 + 24)) 32)" ] || fail "kernel digest"
[ "$HG" = "$(hex "$T/man.bin" $((0xB0 + 24)) 32)" ] || fail "guest digest"

slice "$T/man.bin" 0 232 "$T/root.bin"
ROOT=$(sha "$T/root.bin")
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
sh tools/ots_verify_nan.sh "$ROOT" "$PUB" "$T/sig.hex" ||
  fail "OTS verification"

hexbin() { sh tools/hexbin_nan.sh "$1" "$2" "$3"; }
hexbin "$KIPAD" 64 "$T/i1.bin"; hexbin "$ROOT" 32 "$T/i2.bin"
cat "$T/i1.bin" "$T/i2.bin" > "$T/in.bin"
INNER=$(sha "$T/in.bin")
hexbin "$KOPAD" 64 "$T/o1.bin"; hexbin "$INNER" 32 "$T/o2.bin"
cat "$T/o1.bin" "$T/o2.bin" > "$T/out.bin"
TAG=$(sha "$T/out.bin")
[ "$TAG" = "$(hex "$T/man.bin" 328 32)" ] || fail "HMAC tag"
echo "manifest_verify: OK boot $(printf '%s' "$HB" | cut -c1-16) kernel $(printf '%s' "$HK" | cut -c1-16) guest $(printf '%s' "$HG" | cut -c1-16) LMAX $LMAX"

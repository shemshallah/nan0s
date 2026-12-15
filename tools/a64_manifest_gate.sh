#!/bin/sh
# a64_manifest_gate.sh - A64 boot manifest: NANMAN1 sector at blob+0x900000
# holding the guest length and SHA-256.  The core verifies before copying
# the guest; a bad digest or a tampered guest prints !MAN and never boots.
# Blobs without the magic skip verification (dev/test images).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_manifest: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_manifest.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_manifest: FAIL ($*)" >&2; exit 1; }

sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_test.nas > "$T/t.nan" 2> "$T/e" || { cat "$T/e" >&2; fail emit; }
TMPDIR="$T" sh tools/mkimg_nan.sh "$T/t.nan" "$T/og.bin" >/dev/null 2>&1 || fail mkimg
GS=$(wc -c < "$T/og.bin")
le32() { printf '%08x' "$1" | sed 's/\(..\)\(..\)\(..\)\(..\)/\4\3\2\1/' | xxd -r -p; }
sha256sum "$T/og.bin" | cut -d' ' -f1 | xxd -r -p > "$T/sha.bin"
{ printf 'NANMAN1\000'; le32 1; le32 "$GS"; cat "$T/sha.bin"; head -c 464 /dev/zero; } > "$T/manifest.bin"
cp "$T/sha.bin" "$T/shabad.bin"
printf '\377' | dd of="$T/shabad.bin" bs=1 seek=0 conv=notrunc status=none
{ printf 'NANMAN1\000'; le32 1; le32 "$GS"; cat "$T/shabad.bin"; head -c 464 /dev/zero; } > "$T/manifest_bad.bin"

boot() { # blob outfile
  timeout 40 qemu-system-aarch64 -M virt -m 512M -cpu max -semihosting \
    -nographic -kernel "$1" -serial file:"$2" -monitor none >/dev/null 2>&1 || true
  tr -d '\r' < "$2" | sed '/^$/d' > "$2.out"
}
mkblob() { # manifest-or-empty outfile
  cat src/tests/kan16_a64_core.bin > "$2"
  truncate -s 524288 "$2"
  cat "$T/og.bin" >> "$2"
  if [ -n "$1" ]; then
    truncate -s 9437184 "$2"
    cat "$1" >> "$2"
  fi
}

mkblob "" "$T/blob_noman.bin"; boot "$T/blob_noman.bin" "$T/noman.ser"
grep -q 'NaN/0S core PASS' "$T/noman.ser.out" || { cat -v "$T/noman.ser" >&2; fail "no-manifest dev blob must boot"; }
echo "a64_manifest: no-manifest dev blob boots (skip)"

mkblob "$T/manifest.bin" "$T/blob_good.bin"; boot "$T/blob_good.bin" "$T/good.ser"
grep -q 'NaN/0S core PASS' "$T/good.ser.out" || { cat -v "$T/good.ser" >&2; fail "valid manifest rejected"; }
if grep -q '!MAN' "$T/good.ser.out"; then fail "valid manifest printed !MAN"; fi
echo "a64_manifest: valid manifest verifies and boots"

# SHA-256 two-block padding: guest length 56 mod 64.  Pad the guest with
# zeros (same code, trailing zeros) so the digest exercises sha_tail2.
cp "$T/og.bin" "$T/og56.bin"
pad=$(( (56 - GS % 64 + 64) % 64 )); [ "$pad" -eq 0 ] && pad=64
head -c "$pad" /dev/zero >> "$T/og56.bin"
GS56=$(wc -c < "$T/og56.bin")
sha256sum "$T/og56.bin" | cut -d' ' -f1 | xxd -r -p > "$T/sha56.bin"
{ printf 'NANMAN1\000'; le32 1; le32 "$GS56"; cat "$T/sha56.bin"; head -c 464 /dev/zero; } > "$T/manifest56.bin"
cat src/tests/kan16_a64_core.bin > "$T/blob56.bin"
truncate -s 524288 "$T/blob56.bin"
cat "$T/og56.bin" >> "$T/blob56.bin"
truncate -s 9437184 "$T/blob56.bin"
cat "$T/manifest56.bin" >> "$T/blob56.bin"
boot "$T/blob56.bin" "$T/good56.ser"
grep -q 'NaN/0S core PASS' "$T/good56.ser.out" || { cat -v "$T/good56.ser" >&2; fail "rem-56 manifest rejected (two-block SHA padding)"; }
if grep -q '!MAN' "$T/good56.ser.out"; then fail "rem-56 valid manifest printed !MAN"; fi
echo "a64_manifest: valid manifest with 56-mod-64 guest length boots (two-block padding)"

mkblob "$T/manifest_bad.bin" "$T/blob_badsha.bin"; boot "$T/blob_badsha.bin" "$T/badsha.ser"
grep -q '!MAN' "$T/badsha.ser.out" || { cat -v "$T/badsha.ser" >&2; fail "bad digest accepted"; }
if grep -q 'core PASS' "$T/badsha.ser.out"; then fail "bad digest booted guest"; fi
echo "a64_manifest: bad digest prints !MAN, guest never entered"

cp "$T/blob_good.bin" "$T/blob_badguest.bin"
printf '\377' | dd of="$T/blob_badguest.bin" bs=1 seek=$((524288 + 100)) conv=notrunc status=none
boot "$T/blob_badguest.bin" "$T/badguest.ser"
grep -q '!MAN' "$T/badguest.ser.out" || { cat -v "$T/badguest.ser" >&2; fail "tampered guest accepted"; }
if grep -q 'core PASS' "$T/badguest.ser.out"; then fail "tampered guest booted"; fi
echo "a64_manifest: tampered guest prints !MAN, guest never entered"
echo "a64_manifest: PASS (optional NANMAN1 verify; dev blobs skip)"

#!/bin/sh
# nanpack_x64_gate.sh - the raw-NaN packer runs on x64 and is byte-exact.
#
# Builds an x64 packer image, uses it to pack the 825-word signer guest against
# the x64 GOLD, and compares the body with the reference mkimg body.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/nanpack_x64.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

QEMU=${QEMU_X64:-qemu-system-x86_64}
command -v "$QEMU" >/dev/null 2>&1 || {
  echo "nanpack_x64_gate: SKIP ($QEMU absent)"; exit 0; }
[ -f src/native/nan16_x64.nan ] || {
  echo "nanpack_x64_gate: SKIP (no x64 GOLD)"; exit 0; }

# x64 packer bootstrap.
sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
  -v GUEST=src/tools/nanpack.nan -v CARTS=/dev/null \
  -v OUTB="$T/b.bin" -v OUTG="$T/g.bin" 2> "$T/mk.err" ||
  { echo "nanpack_x64_gate: FAIL (mkimg packer)" >&2; cat "$T/mk.err" >&2; exit 1; }
cat "$T/b.bin" "$T/g.bin" > "$T/packer.img"
sz=$(wc -c < "$T/packer.img"); rem=$((sz % 512))
[ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$T/packer.img"
sh tools/manifest_build.sh "$T/packer.img" >/dev/null 2> "$T/man.err" ||
  { echo "nanpack_x64_gate: FAIL (manifest)" >&2; cat "$T/man.err" >&2; exit 1; }

# Reference body for the same GOLD/guest.
sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
  -v GUEST=src/tools/nansign.nan -v CARTS=/dev/null \
  -v OUTB="$T/eb.bin" -v OUTG="$T/eg.bin" 2> "$T/mk2.err" ||
  { echo "nanpack_x64_gate: FAIL (mkimg expected)" >&2; cat "$T/mk2.err" >&2; exit 1; }
cat "$T/eb.bin" "$T/eg.bin" > "$T/expected.img"
sz=$(wc -c < "$T/expected.img"); rem=$((sz % 512))
[ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$T/expected.img"

NANPACK_PACKER="$T/packer.img" NANPACK_QEMU="$QEMU" NANPACK_MEM=512 \
NANPACK_NOCACHE=1 sh tools/nanpack_build.sh "$T/actual.img" \
  src/tools/nansign.nan src/native/nan16_x64.nan \
  > "$T/pack.log" 2> "$T/pack.err" ||
  { echo "nanpack_x64_gate: FAIL (x64 packer run)" >&2; cat "$T/pack.err" >&2; exit 1; }
cmp -s "$T/expected.img" "$T/actual.img" ||
  { echo "nanpack_x64_gate: FAIL (x64 body differs)" >&2;
    cmp -l "$T/expected.img" "$T/actual.img" | head -8 >&2; exit 1; }
echo "nanpack_x64_gate: PASS (x64 packer body exact)"

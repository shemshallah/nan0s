#!/bin/sh
# nanpack_gate.sh - prove the raw-NaN packer emits the exact mkimg body.
#
# Fast phase (default): a 4,096-word guest, byte-for-byte against mkimg.
# Full phase (NANPACK_FULL=1): the 583,579-word product guest, ~5 minutes.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/nanpack_gate.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

QEMU=${QEMU:-qemu-system-i386}
command -v "$QEMU" >/dev/null 2>&1 || {
  echo "nanpack_gate: SKIP ($QEMU absent)"; exit 0; }

# The committed bootstrap must be reproducible from its source.
sh tools/nasm0_nan.sh -v CMD=emit src/tools/nanpack.nas > "$T/nanpack.nan" 2> "$T/asm.err" ||
  { echo "nanpack_gate: FAIL (nanpack.nas does not assemble)" >&2; cat "$T/asm.err" >&2; exit 1; }
grep -oE '^[0-9A-Fa-f]{4}_[0-9A-Fa-f]{8}_[0-9A-Fa-f]{4}' "$T/nanpack.nan" > "$T/nanpack.w"
grep -oE '^[0-9A-Fa-f]{4}_[0-9A-Fa-f]{8}_[0-9A-Fa-f]{4}' src/tools/nanpack.nan > "$T/nanpack.ref.w"
cmp -s "$T/nanpack.w" "$T/nanpack.ref.w" ||
  { echo "nanpack_gate: FAIL (src/tools/nanpack.nan words are stale)" >&2;
    diff -u "$T/nanpack.ref.w" "$T/nanpack.w" | head -20 >&2; exit 1; }
sh tools/nasm0_check.sh src/tools/nanpack.nan 2> "$T/nanpack.check" ||
  { echo "nanpack_gate: FAIL (committed comments)" >&2; cat "$T/nanpack.check" >&2; exit 1; }

# Expected body straight from the reference packer.
expect() { # GUEST OUT
  sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x86.nan \
    -v GUEST="$1" -v CARTS=/dev/null \
    -v OUTB="$T/eb.bin" -v OUTG="$T/eg.bin" 2> "$T/mk.err" ||
    { echo "nanpack_gate: FAIL (mkimg)" >&2; cat "$T/mk.err" >&2; exit 1; }
  cat "$T/eb.bin" "$T/eg.bin" > "$2"
  sz=$(wc -c < "$2"); rem=$((sz % 512))
  [ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$2"
}

check() { # GUEST LABEL
  expect "$1" "$T/expected.img"
  NANPACK_NOCACHE=1 sh tools/nanpack_build.sh "$T/actual.img" "$1" > "$T/pack.log" 2> "$T/pack.err" ||
    { echo "nanpack_gate: FAIL ($2 packer)" >&2; cat "$T/pack.err" >&2; exit 1; }
  if cmp -s "$T/expected.img" "$T/actual.img"; then
    echo "nanpack_gate: PASS $2 ($(wc -c < "$T/expected.img") bytes)"
  else
    echo "nanpack_gate: FAIL $2 (body differs)" >&2
    cmp -l "$T/expected.img" "$T/actual.img" | head -8 >&2
    exit 1
  fi
}

head -4096 src/nan/nixsched.nan > "$T/small.nan"
check "$T/small.nan" "4096-word guest"
check src/tools/nansign.nan "825-word signer guest (zero padding)"

# Self-host the packer bootstrap: the committed packer packs its own guest and
# the native signer signs it.  With the master seed present the whole image
# must match; otherwise compare the body regions and report the key boundary.
NANPACK_NOCACHE=1 sh tools/nanpack_build.sh "$T/self.img" src/tools/nanpack.nan \
  > "$T/self.log" 2> "$T/self.err" ||
  { echo "nanpack_gate: FAIL (self-host pack)" >&2; cat "$T/self.err" >&2; exit 1; }
if [ -f build/ots/master.hex ]; then
  sh tools/nansign_build.sh "$T/self.img" build/ots/master.hex \
    > "$T/selfsign.log" 2> "$T/selfsign.err" ||
    { echo "nanpack_gate: FAIL (self-host sign)" >&2; cat "$T/selfsign.err" >&2; exit 1; }
  cmp -s "$T/self.img" src/tools/nanpack.img ||
    { echo "nanpack_gate: FAIL (packer image is not self-hosted byte-exact)" >&2;
      cmp -l "$T/self.img" src/tools/nanpack.img | head -8 >&2; exit 1; }
  echo "nanpack_gate: PASS packer bootstrap self-host (byte-exact)"
else
  dd if="$T/self.img" of="$T/self.code" bs=512 count=120 status=none
  dd if=src/tools/nanpack.img of="$T/pack.code" bs=512 count=120 status=none
  cmp -s "$T/self.code" "$T/pack.code" ||
    { echo "nanpack_gate: FAIL (packer boot/kernel body differs)" >&2; exit 1; }
  dd if="$T/self.img" of="$T/self.guest" bs=512 skip=129 count=64 status=none
  dd if=src/tools/nanpack.img of="$T/pack.guest" bs=512 skip=129 count=64 status=none
  cmp -s "$T/self.guest" "$T/pack.guest" ||
    { echo "nanpack_gate: FAIL (packer guest body differs)" >&2; exit 1; }
  echo "nanpack_gate: PASS packer bootstrap body (no master seed; signature skipped)"
fi

if [ "${NANPACK_FULL:-0}" = 1 ]; then
  check src/nan/nixsched.nan "583,579-word product guest"
else
  echo "nanpack_gate: SKIP full product guest (set NANPACK_FULL=1)"
fi
echo "nanpack_gate: PASS"

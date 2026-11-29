#!/bin/sh
# nanpack_gate.sh - prove the raw-NaN packer emits the exact mkimg body.
#
# Fast phase (default): a 4,096-word guest, byte-for-byte against mkimg.
# Full phase (NANPACK_FULL=1): the 530,842-word product guest, ~5 minutes.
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
gawk -f tools/nmk.awk -v CMD=emit src/tools/nanpack.nas > "$T/nanpack.nan" 2> "$T/asm.err" ||
  { echo "nanpack_gate: FAIL (nanpack.nas does not assemble)" >&2; cat "$T/asm.err" >&2; exit 1; }
cmp -s "$T/nanpack.nan" src/tools/nanpack.nan ||
  { echo "nanpack_gate: FAIL (src/tools/nanpack.nan is stale)" >&2;
    diff -u src/tools/nanpack.nan "$T/nanpack.nan" | head -20 >&2; exit 1; }

# Expected body straight from the reference packer.
expect() { # GUEST OUT
  gawk -f tools/mkimg.awk -v NOTOC=1 -v GOLD=src/native/nan16_x86.nan \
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

if [ "${NANPACK_FULL:-0}" = 1 ]; then
  check src/nan/nixsched.nan "530,842-word product guest"
else
  echo "nanpack_gate: SKIP full product guest (set NANPACK_FULL=1)"
fi
echo "nanpack_gate: PASS"

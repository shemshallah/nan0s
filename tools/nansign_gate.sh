#!/bin/sh
# nansign_gate.sh - prove the raw-NaN signer is deterministic and exact.
#
# The shipped image is already signed with the same body and seed.  Re-signing
# it on the native core must reproduce every byte, including the manifest,
# Winternitz signature and anchor.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/nansign_gate.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

QEMU=${QEMU:-qemu-system-i386}
command -v "$QEMU" >/dev/null 2>&1 || {
  echo "nansign_gate: SKIP ($QEMU absent)"; exit 0; }

gawk -f tools/nmk.awk -v CMD=emit src/tools/nansign.nas > "$T/nansign.nan" 2> "$T/asm.err" ||
  { echo "nansign_gate: FAIL (assemble)" >&2; cat "$T/asm.err" >&2; exit 1; }
cmp -s "$T/nansign.nan" src/tools/nansign.nan ||
  { echo "nansign_gate: FAIL (src/tools/nansign.nan is stale)" >&2;
    diff -u src/tools/nansign.nan "$T/nansign.nan" | head -20 >&2; exit 1; }

# The committed signer image must carry the guest built from this source.
NAN0S_IMG="$T/signer.img" NAN0S_GUEST="$PWD/src/tools/nansign.nan" \
  TMPDIR="$T/mk" sh tools/mkall.sh > "$T/signer.log" 2> "$T/signer.err" ||
  { echo "nansign_gate: FAIL (signer image build)" >&2; cat "$T/signer.err" >&2; exit 1; }
dd if="$T/signer.img" of="$T/g1" bs=512 skip=129 count=64 status=none
dd if=src/tools/nansign.img of="$T/g2" bs=512 skip=129 count=64 status=none
cmp -s "$T/g1" "$T/g2" ||
  { echo "nansign_gate: FAIL (src/tools/nansign.img guest is stale)" >&2; exit 1; }

# The committed packer must reproduce the signer image body (the manifest and
# anchor are outside these two regions and are re-signed below).
NANPACK_NOCACHE=1 sh tools/nanpack_build.sh "$T/self.img" src/tools/nansign.nan \
  > "$T/self.log" 2> "$T/self.err" ||
  { echo "nansign_gate: FAIL (self-host body pack)" >&2; cat "$T/self.err" >&2; exit 1; }
dd if="$T/self.img" of="$T/self.code" bs=512 count=120 status=none
dd if=src/tools/nansign.img of="$T/anchor.code" bs=512 count=120 status=none
cmp -s "$T/self.code" "$T/anchor.code" ||
  { echo "nansign_gate: FAIL (signer boot/kernel body differs)" >&2; exit 1; }
dd if="$T/self.img" of="$T/self.guest" bs=512 skip=129 count=64 status=none
dd if=src/tools/nansign.img of="$T/anchor.guest" bs=512 skip=129 count=64 status=none
cmp -s "$T/self.guest" "$T/anchor.guest" ||
  { echo "nansign_gate: FAIL (signer guest body differs)" >&2; exit 1; }

SEED=build/ots/master.hex
[ -f "$SEED" ] || SEED=tools/ots_dev_seed.hex
cp build/nan0s.img "$T/before.img"
cp build/nan0s.img "$T/target.img"
sh tools/nansign_build.sh "$T/target.img" "$SEED" > "$T/sign.log" 2> "$T/sign.err" ||
  { echo "nansign_gate: FAIL (signer)" >&2; cat "$T/sign.err" >&2; exit 1; }
cmp -s "$T/before.img" "$T/target.img" ||
  { echo "nansign_gate: FAIL (re-signed image differs)" >&2;
    cmp -l "$T/before.img" "$T/target.img" | head -8 >&2; exit 1; }
echo "nansign_gate: PASS (native manifest + Winternitz-4 re-sign is byte-exact)"

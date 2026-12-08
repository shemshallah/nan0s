#!/bin/sh
# source_pipeline_gate.sh - source -> assembled -> packed -> signed -> boot.
#
# S0 input is the pre-staged source bundle (nhost builds it from MAIN).
# S1 runs nhost from native blocks; S2 uses the native packer; S3 the native
# signer; S4 is covered by nanbuild_direct_gate; S5 boots the produced image.
# This gate proves the S1-S3 stages and the final boot for a small guest.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/source_pipeline.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
fail() { echo "source_pipeline: FAIL: $*" >&2; exit 1; }

MAIN=src/tests/addr_h_test.nas
[ -f "$MAIN" ] || fail "missing $MAIN"
[ -f src/native/nan16_x86.nan ] || fail "missing x86 GOLD"
[ -f src/tools/nanpack.img ] || fail "missing native packer"
[ -f src/tools/nansign.img ] || fail "missing native signer"

echo "== S0/S1: cached nhost assembles source =="
NHOST_CACHE_LIMIT=120 sh tools/nhost_cache_run.sh "$MAIN" "$T/guest.out" ||
  fail "nhost cache emit"
grep -aE '^[0-9A-Fa-f]{4}_[0-9A-Fa-f]{8}_[0-9A-Fa-f]{4}' "$T/guest.out" |
  sed 's/[[:space:]].*//' > "$T/guest.words"
sh tools/nasm0_nan.sh -v CMD=emit "$MAIN" > "$T/ref.nan" 2> "$T/ref.err" ||
  { cat "$T/ref.err" >&2; fail "nmk reference"; }
grep -aE '^[0-9A-Fa-f]{4}_[0-9A-Fa-f]{8}_[0-9A-Fa-f]{4}' "$T/ref.nan" |
  sed 's/[[:space:]].*//' > "$T/ref.words"
cmp -s "$T/guest.words" "$T/ref.words" || fail "S1 word stream differs from nmk"
echo "S1: $(wc -l < "$T/guest.words") words exact"

echo "== S2: native packer =="
NANPACK_NOCACHE=1 NANPACK_CACHE="$T/npc" \
  sh tools/nanpack_build.sh "$T/body.img" "$T/guest.words" > "$T/pack.out" 2> "$T/pack.err" ||
  { cat "$T/pack.err" >&2; fail "native packer"; }
sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x86.nan \
  -v GUEST="$T/ref.nan" -v CARTS=/dev/null \
  -v OUTB="$T/rb" -v OUTG="$T/rg" 2> "$T/mk.err" ||
  { cat "$T/mk.err" >&2; fail "mkimg reference"; }
cat "$T/rb" "$T/rg" > "$T/refbody.img"
sz=$(wc -c < "$T/refbody.img"); rem=$((sz % 512))
[ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$T/refbody.img"
cmp -s "$T/body.img" "$T/refbody.img" || fail "S2 packed body differs"
echo "S2: body $(stat -c %s "$T/body.img") bytes exact"

echo "== S3: native signer =="
sh tools/nansign_build.sh "$T/body.img" tools/ots_dev_seed.hex > "$T/sign.out" 2> "$T/sign.err" ||
  { cat "$T/sign.err" >&2; fail "native signer"; }
sh tools/manifest_verify.sh "$T/body.img" > "$T/verify.out" 2> "$T/verify.err" ||
  { cat "$T/verify.err" >&2; fail "signed manifest verification"; }
tail -1 "$T/verify.out"

echo "== S4: direct builder engine (separate gate) =="
sh tools/nanbuild_direct_gate.sh > "$T/direct.out" 2> "$T/direct.err" ||
  { cat "$T/direct.err" >&2; fail "direct builder gate"; }
tail -1 "$T/direct.out"

echo "== S5: independent boot =="
truncate -s 1474560 "$T/floppy.img"
dd if="$T/body.img" of="$T/floppy.img" bs=512 count=2880 conv=notrunc status=none
rm -f "$T/ser"
timeout 20 qemu-system-i386 -m 512 -boot order=a \
  -drive format=raw,if=floppy,file="$T/floppy.img" \
  -drive format=raw,if=ide,file="$T/body.img" \
  -display none -serial "file:$T/ser" -no-reboot >/dev/null 2>&1 || true
grep -q '^H$' "$T/ser" || { cat -v "$T/ser" >&2; fail "S5 boot did not reach H"; }
grep -q '!A' "$T/ser" || { cat -v "$T/ser" >&2; fail "S5 boot lost the range trap"; }
echo "source_pipeline: PASS (S0 pre-staged; S1/S2/S3 exact; S4 direct engine; S5 H+!A boot)"

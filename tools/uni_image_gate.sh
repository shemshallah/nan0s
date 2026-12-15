#!/bin/sh
# uni_image_gate.sh - one universal product image: the real x86-64 product
# guest at LBA 129 plus i386, x86-64 and A64 adapters.  The native cores load
# and manifest-verify the shared guest; the packer is NaN code.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/uni.$$"; mkdir -p "$T"
trap 'if [ "${UNI_KEEP:-0}" = 1 ]; then echo "uni_image: kept $T" >&2; else rm -rf "$T"; fi' EXIT INT TERM
fail() { echo "uni_image: FAIL ($*)" >&2; exit 1; }

command -v qemu-system-i386 >/dev/null 2>&1 || fail "no qemu-system-i386"
command -v qemu-system-x86_64 >/dev/null 2>&1 || fail "no qemu-system-x86_64"
command -v qemu-system-aarch64 >/dev/null 2>&1 || fail "no qemu-system-aarch64"

# One product guest stream; the per-image core policy word is 3 (x64 PS/2 +
# native glyph), matching the x86-64 product image.
sh tools/nasm0_nan.sh -v CMD=emit src/gui/gui_sched_boot.nas > "$T/guest.nan" 2> "$T/e" ||
  { cat "$T/e" >&2; fail "guest emit"; }
sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GUEST="$T/guest.nan" \
  -v OUTG="$T/guest_raw" > "$T/mkguest.log" 2>&1 ||
  { cat "$T/mkguest.log" >&2; fail "guest raw"; }
sh tools/cfgpatch.sh "$T/guest_raw" 3 "$T/guest.bin"
GS=$(wc -c < "$T/guest.bin")
[ "$GS" -gt 0 ] || fail "empty guest"

window() { # gold out bootbin
  w_gold=$1; w_out=$2; w_boot=${3:-}
  w_t="$T/w.$$"; rm -rf "$w_t"; mkdir -p "$w_t"
  sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD="$w_gold" \
    -v GUEST="$T/guest.nan" -v CARTS=/dev/null \
    -v OUTB="$w_t/boot" -v OUTG="$w_t/guest_ignored" > "$w_t/mk.log" 2>&1 ||
    { cat "$w_t/mk.log" >&2; fail "mkimg $w_gold"; }
  # Optional boot-sector replacement (the LBA0 selector in the i386
  # window), done before signing so the manifest covers it.
  if [ -n "$w_boot" ]; then
    # Preserve LMAX at boot offset 504 (manifest_build reads it there).
    [ -f "$T/lmax.save" ] || dd if="$w_t/boot" of="$T/lmax.save" bs=1 skip=504 count=4 status=none
    dd if="$w_boot" of="$w_t/boot" bs=512 count=1 conv=notrunc status=none
    dd if="$T/lmax.save" of="$w_t/boot" bs=1 seek=504 conv=notrunc status=none
  fi
  # The last 512 bytes of the 60,928-byte kernel window are unused padding;
  # placing the header there makes the manifest kernel digest cover it.
  [ "$(wc -c < "$w_t/boot")" -eq 66048 ] || fail "bad boot window size"
  dd if="$T/header.bin" of="$w_t/boot" bs=1 seek=60928 conv=notrunc status=none
  cat "$w_t/boot" "$T/guest.bin" > "$w_t/full.img"
  sz=$(wc -c < "$w_t/full.img"); rem=$((sz % 512))
  [ "$rem" -eq 0 ] || dd if=/dev/zero bs=1 count=$((512 - rem)) >> "$w_t/full.img" 2>/dev/null
  sh tools/manifest_build.sh "$w_t/full.img" > /dev/null 2> "$w_t/man.err" ||
    { cat "$w_t/man.err" >&2; fail "manifest $w_gold"; }
  dd if="$w_t/full.img" of="$w_out" bs=512 count=129 status=none
}

cp src/tests/kan16_a64_core.bin "$T/a64.core"
A64S=$(wc -c < "$T/a64.core")
A64SEC=$(( (A64S + 511) / 512 ))
GSET=$(( (GS + 511) / 512 ))
XLBA=$((129 + GSET))
ALBA=$((XLBA + 129))
HLBA=$((ALBA + A64SEC))

# Clean NANUNI1 header: magic, version, guest LBA/bytes/SHA, three adapters.
le32() { printf '%08x' "$1" | sed 's/\(..\)\(..\)\(..\)\(..\)/\4\3\2\1/' | xxd -r -p; }
u64() { le32 "$1"; le32 0; }
{
  printf 'NANUNI1\000'
  le32 1; le32 0; le32 129; le32 "$GS"
  head -c 36 /dev/zero
  le32 3
  le32 1; le32 0; u64 0; u64 129; u64 0; le32 2; le32 0
  le32 2; le32 0; u64 "$XLBA"; u64 129; u64 0; le32 3; le32 0
  le32 3; le32 0; u64 "$ALBA"; u64 "$A64SEC"; u64 0; le32 0; le32 0
} > "$T/header.bin"
truncate -s 512 "$T/header.bin"
sha256sum "$T/guest.bin" | cut -d' ' -f1 | xxd -r -p > "$T/sha.bin"
dd if="$T/sha.bin" of="$T/header.bin" bs=1 seek=24 conv=notrunc status=none


# BIOS boot selector (LBA0): EDD-loads the i386 window (LBA 1) or the
# x86-64 window (patched XLBA+1) per CPUID.LM, patched with XLBA.
clang --target=i386 -c src/boot/uni_selector.S -o "$T/uni_selector.o" || fail "assemble uni_selector"
ld.lld --image-base=0 -Ttext=0x7C00 -e _start -o "$T/uni_selector.elf" "$T/uni_selector.o" || fail "link uni_selector"
llvm-objcopy -O binary "$T/uni_selector.elf" "$T/uni_selector.bin" || fail "objcopy uni_selector"
[ "$(wc -c < "$T/uni_selector.bin")" -eq 512 ] || fail "uni_selector not 512 bytes"
sel_off() { _a=$(llvm-nm "$1" | grep " $2\$" | cut -d' ' -f1); echo $((0x$_a - 0x7C00)); }
le32 "$XLBA" | dd of="$T/uni_selector.bin" bs=1 seek=$(sel_off "$T/uni_selector.elf" xlba_lba) conv=notrunc status=none

window src/native/nan16_x86.nan "$T/i386.win" "$T/uni_selector.bin"
window src/native/nan16_x64.nan "$T/x64.win"
# One staging file, loaded as 8-byte words at 0x400000:
# adapter windows 0/0x200000/0x400000, header 0x800000, sizes 0xC00000,
# guest 0x2000000 (guest is staged last so it cannot overlap the metadata).
: > "$T/stage.bin"
dd if="$T/i386.win" of="$T/stage.bin" bs=512 seek=0 conv=notrunc status=none
dd if="$T/x64.win" of="$T/stage.bin" bs=512 seek=4096 conv=notrunc status=none
dd if="$T/a64.core" of="$T/stage.bin" bs=512 seek=8192 conv=notrunc status=none
dd if="$T/header.bin" of="$T/stage.bin" bs=512 seek=16384 conv=notrunc status=none
size_word() { head -c 2 /dev/zero; le32 "$1"; head -c 2 /dev/zero; }
{ size_word "$(wc -c < "$T/i386.win")"; size_word "$(wc -c < "$T/x64.win")";
  size_word "$A64S"; size_word "$GS"; } > "$T/sizes.bin"
dd if="$T/sizes.bin" of="$T/stage.bin" bs=512 seek=24576 conv=notrunc status=none
dd if="$T/guest.bin" of="$T/stage.bin" bs=512 seek=65536 conv=notrunc status=none
truncate -s $((0x2800000)) "$T/stage.bin"
[ -f src/nan/uni_pack_prod.nan ] || fail "missing src/nan/uni_pack_prod.nan"
aarch64/android/nan_cli --img src/nan/uni_pack_prod.nan --mem 128 \
  --load-words "0x400000:$T/stage.bin" --steps 500000000 \
  --dump-words "0x600000:2097152:$T/uni.img" > "$T/pack.log" 2> "$T/pack.err" ||
  { cat "$T/pack.err" >&2; fail pack; }
[ "$(wc -c < "$T/uni.img")" -eq 16777216 ] || { cat "$T/pack.log" "$T/pack.err" >&2; fail pack-size; }
echo "uni_pack(prod): 16777216 bytes (guest $GS bytes)"
[ -z "${UNI_OUT:-}" ] || cp "$T/uni.img" "$UNI_OUT"

# Layout checks (compare the real bytes, not sector padding).
dd if="$T/uni.img" of="$T/got.guest" bs=1 skip=$((129 * 512)) count=$GS status=none
cmp -s "$T/got.guest" "$T/guest.bin" || fail "guest not at LBA 129"
dd if="$T/uni.img" of="$T/got.x64" bs=1 skip=$((XLBA * 512)) count=66048 status=none
cmp -s "$T/got.x64" "$T/x64.win" || fail "x64 window not at LBA $XLBA"
dd if="$T/uni.img" of="$T/got.a64" bs=1 skip=$((ALBA * 512)) count=$A64S status=none
cmp -s "$T/got.a64" "$T/a64.core" || fail "A64 core not at LBA $ALBA"
dd if="$T/uni.img" of="$T/got.hdr" bs=1 skip=$((HLBA * 512)) count=512 status=none
cmp -s "$T/got.hdr" "$T/header.bin" || fail "header not at LBA $HLBA"
[ "$(od -An -tu4 -j $((HLBA * 512 + 16)) -N4 "$T/uni.img" | tr -d ' \n')" = "129" ] ||
  fail "bad header guest LBA"
[ "$(od -An -tu4 -j $((HLBA * 512 + 20)) -N4 "$T/uni.img" | tr -d ' \n')" = "$GS" ] ||
  fail "bad header guest bytes"
dd if="$T/uni.img" of="$T/signed.i386" bs=1 skip=60928 count=512 status=none
cmp -s "$T/signed.i386" "$T/header.bin" || fail "i386 signed header copy"
dd if="$T/uni.img" of="$T/signed.x64" bs=1 skip=$((XLBA * 512 + 60928)) count=512 status=none
cmp -s "$T/signed.x64" "$T/header.bin" || fail "x64 signed header copy"
echo "uni_image: layout OK (guest LBA 129, x64 LBA $XLBA, A64 LBA $ALBA, header LBA $HLBA)"
echo "uni_image: header signed copy in both x86 manifest kernel windows"

# i386: HDD boot from the unified image; the LBA0 selector chain-loads
# the appended i386 stub copy, which loads the i386 window from LBA 1.
cp "$T/uni.img" "$T/uni_i386.img"
timeout 300 qemu-system-i386 -m 512 \
  -drive format=raw,if=ide,index=0,file="$T/uni_i386.img" \
  -boot c -display none -serial file:"$T/i386.ser" -no-reboot >/dev/null 2>&1 || true
tr -d '\r' < "$T/i386.ser" | sed '/^$/d' > "$T/i386.out"
grep -q 'NaN/0S BOOT' "$T/i386.out" || { cat -v "$T/i386.ser" | head -8 >&2; fail "i386 boot"; }
grep -q 'NANIX SHELL READY' "$T/i386.out" || { cat -v "$T/i386.ser" | head -12 >&2; fail "i386 shell"; }
grep -q 'N64 OK' "$T/i386.out" || { cat -v "$T/i386.ser" | head -12 >&2; fail "i386 n64"; }
grep -q 'GUI READY' "$T/i386.out" || { cat -v "$T/i386.ser" | head -12 >&2; fail "i386 gui"; }
echo "uni_image: i386 product P"

# x86-64: same HDD image; the selector CPUID-probes LM and chain-loads
# the x64 window boot stub at XLBA, which EDD-loads its kernel window.
cp "$T/uni.img" "$T/uni_x64.img"
timeout 300 qemu-system-x86_64 -m 512 \
  -drive format=raw,if=ide,index=0,file="$T/uni_x64.img" \
  -boot c -display none -serial file:"$T/x64.ser" -no-reboot >/dev/null 2>&1 || true
sed 's/^SPEL//' "$T/x64.ser" | tr -d '\r' | sed '/^$/d' > "$T/x64.out"
grep -q 'NaN/0S BOOT' "$T/x64.out" || { cat -v "$T/x64.ser" | head -8 >&2; fail "x64 boot"; }
grep -q 'NANIX SHELL READY' "$T/x64.out" || { cat -v "$T/x64.ser" | head -12 >&2; fail "x64 shell"; }
grep -q 'N64 OK' "$T/x64.out" || { cat -v "$T/x64.ser" | head -12 >&2; fail "x64 n64"; }
grep -q 'GUI READY' "$T/x64.out" || { cat -v "$T/x64.ser" | head -12 >&2; fail "x64 gui"; }
echo "uni_image: x64 product P"

# A64: core from the image plus the same shared guest words and a
# NANMAN1 manifest sector at blob+0x900000 (guest SHA-256, verified by
# the core before the guest is copied).
dd if="$T/uni.img" of="$T/a64.core.ext" bs=512 skip="$ALBA" count="$A64SEC" status=none
cat "$T/a64.core.ext" > "$T/blob.bin"
truncate -s 524288 "$T/blob.bin"
cat "$T/guest.bin" >> "$T/blob.bin"
{ printf 'NANMAN1\000'; le32 1; le32 "$GS"; cat "$T/sha.bin"; head -c 464 /dev/zero; } > "$T/a64man.bin"
truncate -s 9437184 "$T/blob.bin"
cat "$T/a64man.bin" >> "$T/blob.bin"
timeout 300 qemu-system-aarch64 -M virt -m 512M -cpu max -semihosting \
  -nographic -kernel "$T/blob.bin" \
  -drive if=none,id=d0,format=raw,file="$T/uni.img" \
  -device virtio-blk-device,drive=d0 \
  -serial file:"$T/a64.ser" -monitor none >/dev/null 2>&1 || true
tr -d '\r' < "$T/a64.ser" | sed '/^$/d' > "$T/a64.out"
grep -q 'NaN/0S BOOT' "$T/a64.out" || { cat -v "$T/a64.ser" | head -8 >&2; fail "A64 boot"; }
grep -q 'NANIX SHELL READY' "$T/a64.out" || { cat -v "$T/a64.ser" | head -12 >&2; fail "A64 shell"; }
grep -q 'N64 OK' "$T/a64.out" || { cat -v "$T/a64.ser" | head -12 >&2; fail "A64 n64"; }
echo "uni_image: A64 product P"

# The A64 manifest must reject a modified guest before it is copied.
cp "$T/blob.bin" "$T/blob_bad.bin"
printf '\377' | dd of="$T/blob_bad.bin" bs=1 seek=$((524288 + 100)) conv=notrunc status=none
timeout 180 qemu-system-aarch64 -M virt -m 512M -cpu max -semihosting \
  -nographic -kernel "$T/blob_bad.bin" \
  -drive if=none,id=d0,format=raw,file="$T/uni.img" \
  -device virtio-blk-device,drive=d0 \
  -serial file:"$T/a64bad.ser" -monitor none >/dev/null 2>&1 || true
tr -d '\r' < "$T/a64bad.ser" | sed '/^$/d' > "$T/a64bad.out"
grep -q '!MAN' "$T/a64bad.out" || { cat -v "$T/a64bad.ser" | head -8 >&2; fail "A64 tampered guest accepted"; }
if grep -q 'NANIX SHELL READY' "$T/a64bad.out"; then fail "A64 tampered guest booted"; fi
echo "uni_image: A64 tamper rejected P"

# The native manifest must reject a modified shared guest.
cp "$T/uni.img" "$T/bad.img"
printf '\377' | dd of="$T/bad.img" bs=1 seek=$((129 * 512 + 100)) conv=notrunc status=none
timeout 180 qemu-system-i386 -m 512 \
  -drive format=raw,if=ide,index=0,file="$T/bad.img" \
  -boot c -display none -serial file:"$T/bad.ser" -no-reboot >/dev/null 2>&1 || true
tr -d '\r' < "$T/bad.ser" | sed '/^$/d' > "$T/bad.out"
grep -q '!MAN' "$T/bad.out" || { cat -v "$T/bad.ser" | head -8 >&2; fail "tampered guest accepted"; }
if grep -q 'NaN/0S BOOT' "$T/bad.out"; then fail "tampered guest booted"; fi
echo "uni_image: tamper rejected P"

echo "uni_image: PASS (one product guest; NANIX SHELL READY on i386, x64 and A64)"

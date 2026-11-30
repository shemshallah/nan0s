#!/bin/sh
# source_singleboot_gate.sh - S0-S5 with one native boot for S1-S4.
#
# S0  pre-staged source bundle, GOLD text and header disk image (host fixture)
# S1  nhost runs from its native block cache and emits 65,536 words
# S2  nanpack runs from its native cache on the same disk, in the same boot
# S3  nansign runs from its native cache and signs the body, in the same boot
# S4  the supervisor checks the signed manifest magic on the primary slave
# S5  the produced image boots independently and prints H + !A
#
# The supervisor boots once; the host only provides the pre-staged fixtures
# and an independent mkimg/nansign reference for comparison.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/source_singleboot.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
fail() { echo "source_singleboot: FAIL: $*" >&2; exit 1; }

MAIN=src/tests/addr_h_test.nas
GOLD=src/native/nan16_x86.nan
[ -f "$MAIN" ] || fail "missing $MAIN"
[ -f "$GOLD" ] || fail "missing $GOLD"

echo "== build native caches and supervisor =="
sh tools/nhost_cache_build.sh > "$T/nhost_build.out" 2> "$T/nhost_build.err" ||
  { cat "$T/nhost_build.err" >&2; fail "nhost cache build"; }
sh tools/tool_cache_build.sh nanpack > "$T/np_build.out" 2> "$T/np_build.err" ||
  { cat "$T/np_build.err" >&2; fail "nanpack cache build"; }
sh tools/tool_cache_build.sh nansign > "$T/ns_build.out" 2> "$T/ns_build.err" ||
  { cat "$T/ns_build.err" >&2; fail "nansign cache build"; }
sh tools/source_sup_build.sh > "$T/sup_build.out" 2> "$T/sup_build.err" ||
  { cat "$T/sup_build.err" >&2; fail "supervisor build"; }
tail -1 "$T/sup_build.out"

NH_MASK=$(cat build/nhost_cache/mask_base)
NP_N=$(cat build/tool_cache/nanpack/N)
NS_N=$(cat build/tool_cache/nansign/N)
NP_MASK=$(printf '0x%X' $((0x8000000 + NP_N * 512)))
NS_MASK=$(printf '0x%X' $((0x9000000 + NS_N * 512)))

echo "== S1 reference: native nhost cache =="
sh tools/nhost_cache_run.sh "$MAIN" "$T/ref.nan" > "$T/ref.out" 2> "$T/ref.err" ||
  { cat "$T/ref.err" >&2; fail "reference nhost"; }
grep -aE '^[0-9A-Fa-f]{4}_[0-9A-Fa-f]{8}_[0-9A-Fa-f]{4}' "$T/ref.nan" |
  sed 's/[[:space:]].*//' > "$T/ref.words"
[ "$(wc -l < "$T/ref.words")" -eq 65536 ] || fail "reference words != 65536"
grep -aq ';END words=00010000 .*err=00000000 .*mirror=00000000' "$T/ref.nan" ||
  fail "reference END is not clean"

echo "== S2/S3 reference: mkimg + native nansign =="
gawk -f tools/mkimg.awk -v NOTOC=1 -v GOLD="$GOLD" -v GUEST="$T/ref.nan" \
  -v CARTS=/dev/null -v OUTB="$T/rb" -v OUTG="$T/rg" 2> "$T/mk.err" ||
  { cat "$T/mk.err" >&2; fail "mkimg reference"; }
cat "$T/rb" "$T/rg" > "$T/refbody.img"
sz=$(wc -c < "$T/refbody.img"); rem=$((sz % 512))
[ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$T/refbody.img"
cp "$T/refbody.img" "$T/refsigned.img"
sh tools/nansign_build.sh "$T/refsigned.img" tools/ots_dev_seed.hex > "$T/refsign.out" 2> "$T/refsign.err" ||
  { cat "$T/refsign.err" >&2; fail "reference nansign"; }
sh tools/manifest_verify.sh "$T/refsigned.img" > "$T/refverify.out" 2>&1 ||
  { cat "$T/refverify.out" >&2; fail "reference manifest"; }
tail -1 "$T/refverify.out"

echo "== prepare pre-staged S0 master/slave =="
truncate -s 16777216 "$T/master.img"
truncate -s 16777216 "$T/slave.img"
awk -f tools/nhost_bundle.awk -v MAIN="$MAIN" > "$T/bundle"
sz=$(wc -c < "$T/bundle"); rem=$((sz % 512))
[ "$rem" -eq 0 ] || dd if=/dev/zero bs=1 count=$((512 - rem)) >> "$T/bundle" 2>/dev/null
dd if="$T/bundle" of="$T/master.img" bs=512 seek=2048 conv=notrunc status=none
dd if="$GOLD" of="$T/master.img" bs=512 seek=1001 conv=notrunc status=none

echo "== S1-S4: one supervisor boot =="
MHEX=$(tr -d ' \r\n' < tools/ots_dev_seed.hex)
set +e
t0=$(date +%s)
timeout 400 qemu-system-x86_64 -m 512 -kernel build/source_sup/supervisor.elf \
  -display none -serial "file:$T/sup.ser" \
  -device isa-debug-exit,iobase=0xf4,iosize=0x04 -no-reboot \
  -device loader,file=build/source_sup/nhost.bin,addr=0x10000000,force-raw=on \
  -device loader,file=build/tool_cache/nanpack/tool.bin,addr=0x10010000,force-raw=on \
  -device loader,file=build/tool_cache/nansign/tool.bin,addr=0x10020000,force-raw=on \
  -device loader,file=build/nhost_cache/nhost.cache,addr=0x2000000,force-raw=on \
  -device loader,file=build/nhost_cache/nhost.masks,addr="$NH_MASK",force-raw=on \
  -device loader,file=build/tool_cache/nanpack/tool.cache,addr=0x8000000,force-raw=on \
  -device loader,file=build/tool_cache/nanpack/tool.masks,addr="$NP_MASK",force-raw=on \
  -device loader,file=build/tool_cache/nansign/tool.cache,addr=0x9000000,force-raw=on \
  -device loader,file=build/tool_cache/nansign/tool.masks,addr="$NS_MASK",force-raw=on \
  -drive format=raw,if=ide,index=0,file="$T/master.img" \
  -drive format=raw,if=ide,index=1,file="$T/slave.img" \
  -fw_cfg name=opt/nan0s/seed,string="$MHEX" >/dev/null 2>"$T/sup.err"
rc=$?
t1=$(date +%s)
set -e
[ "$rc" -eq 33 ] || { tail -20 "$T/sup.err" >&2; cat -v "$T/sup.ser" >&2; fail "supervisor rc=$rc"; }
grep -aq '^SUPERVISOR$' "$T/sup.ser" || fail "no SUPERVISOR marker"
grep -aq '^NHOST 00010000 err 00000000 mir 00000000$' "$T/sup.ser" ||
  { cat -v "$T/sup.ser" >&2; fail "S1 count/error mismatch"; }
grep -aq '^TEXT 00130000$' "$T/sup.ser" || fail "S1 text length mismatch"
grep -aq '^PACK$' "$T/sup.ser" || fail "S2 did not run"
grep -aq '^;END$' "$T/sup.ser" || fail "S2 packer did not finish"
grep -aq '^SIGN$' "$T/sup.ser" || fail "S3 did not run"
grep -aq '^;SIGNED$' "$T/sup.ser" || fail "S3 signer did not finish"
grep -aq '^SUP DONE$' "$T/sup.ser" || fail "S4 manifest check did not finish"
echo "supervisor: $(stat -c %s "$T/slave.img") bytes, $((t1 - t0))s, S1-S4 complete"

echo "== S4: compare with independent reference =="
rsz=$(stat -c %s "$T/refsigned.img")
cmp -s "$T/refsigned.img" "$T/refbody.img" && fail "reference signer did not change the image"
head -c "$rsz" "$T/slave.img" > "$T/got.img"
cmp -s "$T/got.img" "$T/refsigned.img" ||
  { cmp -l "$T/got.img" "$T/refsigned.img" | head -5 >&2 || true; fail "supervisor image differs from reference"; }
sh tools/manifest_verify.sh "$T/slave.img" > "$T/verify.out" 2>&1 ||
  { cat "$T/verify.out" >&2; fail "supervisor manifest verification"; }
tail -1 "$T/verify.out"
echo "S4: signed image is byte-identical ($rsz bytes)"

echo "== S5: boot the produced image =="
truncate -s 1474560 "$T/floppy.img"
dd if="$T/slave.img" of="$T/floppy.img" bs=512 count=2880 conv=notrunc status=none
set +e
timeout 25 qemu-system-i386 -m 512 -boot order=a \
  -drive format=raw,if=floppy,file="$T/floppy.img" \
  -drive format=raw,if=ide,index=0,file="$T/slave.img" \
  -display none -serial "file:$T/s5.ser" -no-reboot >/dev/null 2>"$T/s5.err"
set -e
grep -aq '^H$' "$T/s5.ser" || { cat -v "$T/s5.ser" >&2; fail "S5 did not reach H"; }
grep -aq '!A' "$T/s5.ser" || { cat -v "$T/s5.ser" >&2; fail "S5 lost the range trap"; }
echo "S5: H + !A"

echo "source_singleboot: PASS (S0 pre-staged; S1 nhost 65,536 words; S2 pack; S3 sign; S4 manifest exact; S5 boot)"

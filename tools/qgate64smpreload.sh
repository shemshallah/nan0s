#!/bin/sh
# qgate64smpreload.sh - CR3/TLB generation, shootdown and reloaded block.
#
# Translates three NaN-emitted blocks (PC 0 adds 1, PC 1 adds 2, PC 1 reload
# adds 3).  After the AP's LAPIC is ready, CPU0 replaces the shared PC1 code
# with the +3 block, bumps the generation to 2, reloads its own CR3 and sends
# a shootdown IPI.  CPU1 reloads CR3, acknowledges generation 2, then receives
# the handoff work item and executes the reloaded block under its own root.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C

QEMU_BIN=${QEMU:-qemu-system-x86_64}
command -v "$QEMU_BIN" >/dev/null 2>&1 || {
  echo "qgate64smpreload: SKIP (no $QEMU_BIN)"; exit 0; }

TMPBASE=${QSMPRELOAD_TMP:-${TMPDIR:-/tmp}}
if ! mkdir -p "$TMPBASE" 2>/dev/null; then TMPBASE="$PWD/build"; mkdir -p "$TMPBASE"; fi
T="$TMPBASE/qgate64smpreload.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
TIMEOUT=${QSMPRELOAD_TIMEOUT:-90}

# ----------------------------------------------------- translate three blocks
awk -f tools/nmk.awk -v CMD=emit src/tests/xlate64_smpcache.nas \
  > "$T/t.nan" 2> "$T/emit.err"
WORDS=$(sed -n 's/^words //p' "$T/emit.err" | tail -1)
[ -n "$WORDS" ] || { echo "qgate64smpreload: FAIL (no word count)"; cat "$T/emit.err"; exit 1; }
[ $((WORDS * 8)) -le $((0x20000)) ] || {
  echo "qgate64smpreload: FAIL (translator image overlaps 0x20000)"; exit 1; }
awk -f tools/nmk.awk -v CMD=check "$T/t.nan" 2> "$T/check.err"
grep -q '^check: 0 mismatches$' "$T/check.err" || {
  echo "qgate64smpreload: FAIL (nmk check)"; cat "$T/check.err"; exit 1; }

timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 32 --steps 200000 \
  --serial --dump-bytes "0x20000:1536:$T/raw.bin" >/dev/null 2> "$T/nc.err" || true
[ -s "$T/raw.bin" ] || {
  echo "qgate64smpreload: FAIL (nan_cli emitted no bytes)"; cat "$T/nc.err"; exit 1; }

python3 - "$T/raw.bin" "$T/block0.bin" "$T/block1.bin" "$T/block1b.bin" <<'PY'
import sys
d = open(sys.argv[1], 'rb').read()
assert len(d) == 1536, len(d)
def cut(off, tag):
    h = d[off:off + 0x200]
    k = h.rfind(b'\xc3')
    assert k > 0, tag + ' has no RET'
    return h[:k + 1]
b0 = cut(0x000, 'block0')
b1 = cut(0x200, 'block1')
b1b = cut(0x400, 'block1b')
assert b0.startswith(bytes.fromhex('8b0425040005000501000000')), \
    ('bad block0 ADDI r1,r1,1 prefix', b0[:16].hex())
assert b1.startswith(bytes.fromhex('8b0425040005000502000000')), \
    ('bad block1 ADDI r1,r1,2 prefix', b1[:16].hex())
assert b1b.startswith(bytes.fromhex('8b0425040005000503000000')), \
    ('bad block1b ADDI r1,r1,3 prefix', b1b[:16].hex())
for name, b in (('block0', b0), ('block1', b1), ('block1b', b1b)):
    assert bytes.fromhex('8b042508000500') in b, name + ': no load of r2'
    assert bytes.fromhex('8b04250c000500') in b, name + ': no load of r3'
    assert bytes.fromhex('8b0c2504000500') in b, name + ': no load of r1'
    assert bytes.fromhex('c70425000c050001000000c3') in b, name + ': no HALT tail'
    assert b.count(b'\xc3') == 1, name + ': extra RET byte'
    assert len(b) <= 0x100, (name + ' too large', len(b))
open(sys.argv[2], 'wb').write(b0)
open(sys.argv[3], 'wb').write(b1)
open(sys.argv[4], 'wb').write(b1b)
print('block0 %d block1 %d block1b %d bytes' % (len(b0), len(b1), len(b1b)))
PY

# ------------------------------------------------------------ AP trampoline
clang --target=x86_64-none-elf -c src/native64/smp_tramp.S -o "$T/tramp.o"
ld.lld -m elf_x86_64 --image-base=0 -Ttext=0x8000 -e _start \
  -o "$T/tramp.elf" "$T/tramp.o"
llvm-objcopy -O binary "$T/tramp.elf" "$T/tramp.bin"
TSZ=$(wc -c < "$T/tramp.bin")
[ "$TSZ" -gt 0 ] && [ "$TSZ" -le 4096 ] || {
  echo "qgate64smpreload: FAIL (trampoline size $TSZ)"; exit 1; }

cat > "$T/blob.S" <<EOF
.section .rodata
.p2align 3
.global block0
block0:
.incbin "$T/block0.bin"
.global block0_end
block0_end:
.p2align 3
.global block1
block1:
.incbin "$T/block1.bin"
.global block1_end
block1_end:
.p2align 3
.global block1b
block1b:
.incbin "$T/block1b.bin"
.global block1b_end
block1b_end:
.p2align 3
.global smp_tramp_blob
smp_tramp_blob:
.incbin "$T/tramp.bin"
.global smp_tramp_blob_end
smp_tramp_blob_end:
.text
EOF

# ------------------------------------------------------------------- kernel
clang --target=x86_64-none-elf -c src/native64/s1_boot.S -o "$T/boot.o"
clang --target=x86_64-none-elf -c src/native64/s1_smp_isr.S -o "$T/isr.o"
clang --target=x86_64-none-elf -std=gnu99 -O2 -Wall -Wextra \
  -DBLOCK_SMP -DBLOCK_SMP_CACHE -DBLOCK_SMP_TIMER -DBLOCK_SMP_HANDOFF \
  -DBLOCK_SMP_FRAME -DBLOCK_SMP_SHOOT \
  -ffreestanding -fno-builtin -fno-stack-protector -mno-red-zone \
  -mno-sse -mno-mmx -mno-avx \
  -c src/tests/native64/s1_smp.c -o "$T/smp.o"
clang --target=x86_64-none-elf -c "$T/blob.S" -o "$T/blob.o"
ld.lld -m elf_x86_64 -T src/native64/s1_kabi.ld -e _start \
  -o "$T/s1.elf" "$T/boot.o" "$T/smp.o" "$T/isr.o" "$T/blob.o"
llvm-objcopy -O binary "$T/s1.elf" "$T/s1.bin"
[ "$(wc -c < "$T/s1.bin")" -le 65536 ] || {
  echo "qgate64smpreload: FAIL (S1 reload-SMP image > 64 KiB)"; exit 1; }
BSS_END=$(llvm-nm "$T/s1.elf" | awk '$3=="__bss_end"{print $1}')
[ -n "$BSS_END" ] || { echo "qgate64smpreload: FAIL (no __bss_end)"; exit 1; }
[ $((0x$BSS_END)) -le $((0x30000)) ] || {
  echo "qgate64smpreload: FAIL (BSS overlaps page tables)"; exit 1; }

clang --target=i386-none-elf -c src/native64/s1_bootsec.S -o "$T/bootsec.o"
ld.lld -m elf_i386 --image-base=0 -Ttext=0x7C00 -e _start \
  -o "$T/bootsec.elf" "$T/bootsec.o"
llvm-objcopy -O binary "$T/bootsec.elf" "$T/bootsec.bin"
[ "$(wc -c < "$T/bootsec.bin")" -eq 512 ] || {
  echo "qgate64smpreload: FAIL (bad boot fixture size)"; exit 1; }
cat "$T/bootsec.bin" "$T/s1.bin" > "$T/img"
truncate -s 1474560 "$T/img"

# --------------------------------------------------------------- transcript
rm -f "$T/com"
timeout "$TIMEOUT" "$QEMU_BIN" -m 256M -smp 2 \
  -drive format=raw,if=floppy,file="$T/img" -boot a \
  -device isa-debug-exit,iobase=0xf4,iosize=0x04 \
  -display none -serial "file:$T/com" -no-reboot >/dev/null 2>&1 || true

expected='NAN0S BLOCK SMP CACHE x86_64
BLOCK SMP CACHE cpus=2
BLOCK RELOAD core0 pc=0 r1=0x12 slot=0x12 done=0x12 hit=1 miss=1 priv=0 timer=1 ipi=1 sched=1 handoff=0 ist=1 gen=2 ack=2 reload=0
BLOCK RELOAD core1 pc=1 r1=0x26 slot=0x26 done=0x26 hit=1 miss=1 priv=0 timer=1 ipi=3 sched=1 handoff=1 ist=1 gen=2 ack=2 reload=1
BLOCK SMP RELOAD PASS'
got=$(cat "$T/com" 2>/dev/null || true)
cat "$T/com" 2>/dev/null || true
[ "$got" = "$expected" ] || {
  echo "qgate64smpreload: FAIL (COM1 transcript)"; exit 1; }
echo "qgate64smpreload: PASS (CR3/TLB generation 2, shootdown ack on both CPUs, reloaded +3 block executed)"

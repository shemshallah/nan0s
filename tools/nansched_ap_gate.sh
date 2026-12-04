#!/bin/sh
# nansched_ap_gate.sh - real nsched_* policy on both F1 APs.
#
# Each physical CPU runs the same NaN image, builds a private scheduler
# context/arena/frames and a private NanCore record range (ctx[17]), then
# rotates two tasks with pop/tick/preempt.  The S1 kernel runs the image as a
# single guest task per CPU (task B stays blocked), reads the per-CPU results
# and requires the exact two-CPU transcript.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C

QEMU_BIN=${QEMU:-qemu-system-x86_64}
command -v "$QEMU_BIN" >/dev/null 2>&1 || {
  echo "nansched_ap: SKIP (no $QEMU_BIN)"; exit 0; }

TMPBASE=${NSCHED_AP_TMP:-${TMPDIR:-/tmp}}
if ! mkdir -p "$TMPBASE" 2>/dev/null; then TMPBASE="$PWD/build"; mkdir -p "$TMPBASE"; fi
T="$TMPBASE/nansched_ap.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
TIMEOUT=${NSCHED_AP_TIMEOUT:-120}

# ---------------------------------------------------------------- NaN image
awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels.txt" \
  src/tests/nansched_ap_test.nas > "$T/test.nan" 2> "$T/emit.err"
WORDS=$(sed -n 's/^words //p' "$T/emit.err" | tail -1)
[ -n "$WORDS" ] || { echo "nansched_ap: FAIL (no word count)"; cat "$T/emit.err"; exit 1; }
[ "$WORDS" -le 8192 ] || { echo "nansched_ap: FAIL (image $WORDS words overlaps 0x2000)"; exit 1; }

awk -f tools/nmk.awk -v CMD=check "$T/test.nan" 2> "$T/check.err"
grep -q '^check: 0 mismatches$' "$T/check.err" || {
  echo "nansched_ap: FAIL (nmk check)"; cat "$T/check.err"; exit 1; }

for sym in nsp_cpu nsp_fence nsp_cas nsp_fetch_add nsp_trylock nsp_unlock \
           nsched_init nsched_nc_base nsched_pop nsched_tick nsched_preempt; do
  grep -q "^$sym " "$T/labels.txt" || {
    echo "nansched_ap: FAIL (missing symbol $sym)"; exit 1; }
done

awk '{
  line=$0; sub(/;.*/, "", line); gsub(/^[ \t]+|[ \t]+$/, "", line)
  n=split(line, a, "_")
  if (n==3 && length(a[1])==4 && length(a[2])==8 && length(a[3])==4) {
    printf "%s%s%s%s%s%s%s%s", \
      substr(a[3],3,2), substr(a[3],1,2), \
      substr(a[2],7,2), substr(a[2],5,2), substr(a[2],3,2), substr(a[2],1,2), \
      substr(a[1],3,2), substr(a[1],1,2)
  }
}' "$T/test.nan" | xxd -r -p > "$T/test.bin"
[ "$(wc -c < "$T/test.bin")" -eq $((WORDS * 8)) ] || {
  echo "nansched_ap: FAIL (NaN image conversion)"; exit 1; }

# ------------------------------------------------------------- AP trampoline
clang --target=x86_64-none-elf -c src/native64/smp_tramp.S -o "$T/tramp.o"
ld.lld -m elf_x86_64 --image-base=0 -Ttext=0x8000 -e _start -o "$T/tramp.elf" "$T/tramp.o"
llvm-objcopy -O binary "$T/tramp.elf" "$T/tramp.bin"
TSZ=$(wc -c < "$T/tramp.bin")
[ "$TSZ" -gt 0 ] && [ "$TSZ" -le 4096 ] || {
  echo "nansched_ap: FAIL (trampoline size $TSZ)"; exit 1; }

cat > "$T/blob.S" <<EOF
.section .rodata
.p2align 3
.global smp_nan_image
smp_nan_image:
.incbin "$T/test.bin"
.global smp_nan_image_end
smp_nan_image_end:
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
clang --target=x86_64-none-elf -std=gnu99 -O2 -Wall -Wextra -DNSCHED_AP \
  -ffreestanding -fno-builtin -fno-stack-protector -mno-red-zone \
  -mno-sse -mno-mmx -mno-avx \
  -c src/tests/native64/s1_smp.c -o "$T/smp.o"
clang --target=x86_64-none-elf -c "$T/blob.S" -o "$T/blob.o"
ld.lld -m elf_x86_64 -T src/native64/s1_kabi.ld -e _start \
  -o "$T/s1.elf" "$T/boot.o" "$T/smp.o" "$T/isr.o" "$T/blob.o"
llvm-objcopy -O binary "$T/s1.elf" "$T/s1.bin"
[ "$(wc -c < "$T/s1.bin")" -le 65536 ] || {
  echo "nansched_ap: FAIL (S1 image > 64 KiB)"; exit 1; }
BSS_END=$(llvm-nm "$T/s1.elf" | awk '$3=="__bss_end"{print $1}')
[ -n "$BSS_END" ] || { echo "nansched_ap: FAIL (no __bss_end)"; exit 1; }
[ $((0x$BSS_END)) -le $((0x30000)) ] || {
  echo "nansched_ap: FAIL (BSS overlaps page tables)"; exit 1; }

clang --target=i386-none-elf -c src/native64/s1_bootsec.S -o "$T/bootsec.o"
ld.lld -m elf_i386 --image-base=0 -Ttext=0x7C00 -e _start \
  -o "$T/bootsec.elf" "$T/bootsec.o"
llvm-objcopy -O binary "$T/bootsec.elf" "$T/bootsec.bin"
[ "$(wc -c < "$T/bootsec.bin")" -eq 512 ] || {
  echo "nansched_ap: FAIL (bad boot fixture size)"; exit 1; }
cat "$T/bootsec.bin" "$T/s1.bin" > "$T/img"
truncate -s 1474560 "$T/img"

# --------------------------------------------------------------- transcript
rm -f "$T/com"
timeout "$TIMEOUT" "$QEMU_BIN" -m 256 -smp 2 \
  -drive format=raw,if=floppy,file="$T/img" -boot a \
  -device isa-debug-exit,iobase=0xf4,iosize=0x04 \
  -display none -serial "file:$T/com" -no-reboot >/dev/null 2>&1 || true

cat > "$T/expect" <<'EOF'
NAN0S SMP x86_64
SMP BSP apic=0 cpus=2
SMP AP cpu=1 apic=1 online timer=1
SMP IPI cpu=0 -> cpu=1 vec=0x41
SMP TIMER cpu=0 ticks=1
SMP TIMER cpu=1 ticks=1
SMP IPI cpu=0 -> cpu=0 vec=0x41
NSCHED AP cpu=0 a=32 b=32 sw=64 last=1 q=2 cur=0xFFFF timer=1 ipi=1
NSCHED AP cpu=1 a=32 b=32 sw=64 last=1 q=2 cur=0xFFFF timer=1 ipi=1
NSCHED AP PASS cpus=2
EOF
if ! diff -u "$T/expect" "$T/com" > "$T/diff" 2>&1; then
  echo "nansched_ap: FAIL (COM1 transcript differs)"; cat "$T/diff"; exit 1; fi
echo "nansched_ap: PASS (2 real APs, per-AP nsched contexts/NanCore records, pop/tick/preempt trap-frame rotation, $WORDS-word image)"

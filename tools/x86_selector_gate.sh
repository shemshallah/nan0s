#!/bin/sh
# x86_selector_gate.sh - BIOS mode selector: sector 0 probes CPUID long
# mode and chain-loads the x86-64 stub (LBA 1) or the i386 stub (LBA 2).
# Boots the assembled floppy on all three CPU models.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/x86sel.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "x86_selector: FAIL ($*)" >&2; exit 1; }
command -v clang >/dev/null || fail "no clang"
command -v llvm-objcopy >/dev/null || fail "no llvm-objcopy"

for f in x86_selector x86_stub_x64 x86_stub_i386; do
  clang --target=i386 -c "src/boot/$f.S" -o "$T/$f.o" || fail "assemble $f"
  llvm-objcopy -O binary "$T/$f.o" "$T/$f.bin" || fail "objcopy $f"
  sz=$(wc -c < "$T/$f.bin")
  [ "$sz" -le 512 ] || fail "$f too big ($sz bytes)"
done
truncate -s 1474560 "$T/floppy.img"
dd if="$T/x86_selector.bin" of="$T/floppy.img" bs=512 seek=0 conv=notrunc status=none
dd if="$T/x86_stub_x64.bin" of="$T/floppy.img" bs=512 seek=1 conv=notrunc status=none
dd if="$T/x86_stub_i386.bin" of="$T/floppy.img" bs=512 seek=2 conv=notrunc status=none
[ "$(od -An -tu1 -j510 -N2 "$T/floppy.img" | tr -d ' \n')" = "85170" ] || fail "selector boot signature"

boot() { # qemu-bin cpu-args want-label outfile
  timeout 15 "$1" -m 64 $2 \
    -drive format=raw,if=floppy,file="$T/floppy.img" \
    -boot a -display none -serial file:"$4" -no-reboot >/dev/null 2>&1 || true
}

boot qemu-system-x86_64 "-cpu qemu64" x64 "$T/x64.ser"
grep -q 'L' "$T/x64.ser" || { cat -v "$T/x64.ser" >&2; fail "long-mode CPU did not take x64 stub"; }
echo "x86_selector: qemu64 (LM) -> x64 stub OK"

boot qemu-system-x86_64 "-cpu qemu32" i386 "$T/x32.ser"
grep -q '3' "$T/x32.ser" || { cat -v "$T/x32.ser" >&2; fail "no-LM x86_64 CPU did not take i386 stub"; }
echo "x86_selector: qemu32 on x86_64 (no LM) -> i386 stub OK"

boot qemu-system-i386 "" i386 "$T/i386.ser"
grep -q '3' "$T/i386.ser" || { cat -v "$T/i386.ser" >&2; fail "i386 did not take i386 stub"; }
echo "x86_selector: i386 -> i386 stub OK"
echo "x86_selector: PASS (CPUID LM probe selects x64/i386 boot stub)"

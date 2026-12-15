#!/bin/sh
# rv64_core_gate.sh - RISC-V64 native core bring-up: assemble
# src/native/kan16_rv.S with clang, pack it ahead of the portable
# a64_test guest words, and boot on qemu-system-riscv64 -M virt
# (-bios none, M-mode at 0x80000000).  Requires the exact serial
# "NaN/0S core PASS" from src/tests/a64_test.nas (checks 1-23).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-riscv64 >/dev/null || {
  echo "rv64_core: SKIP (qemu-system-riscv64 not installed)"; exit 0; }
command -v clang >/dev/null || { echo "rv64_core: SKIP (no clang)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/rv64_core.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "rv64_core: FAIL ($*)" >&2; exit 1; }

clang --target=riscv64 -march=rv64imafdc -nostdlib -Wl,-Ttext=0x80000000 \
  -o "$T/rv.elf" src/native/kan16_rv.S || fail "assemble kan16_rv.S"
llvm-objcopy -O binary "$T/rv.elf" "$T/rv.bin" || fail "objcopy"
[ "$(wc -c < "$T/rv.bin")" -le 131072 ] || fail "core larger than guest offset window"

sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_test.nas > "$T/t.nan" 2> "$T/e" || { cat "$T/e" >&2; fail emit; }
TMPDIR="$T" sh tools/mkimg_nan.sh "$T/t.nan" "$T/og.bin" >/dev/null 2>&1 || fail "guest words"
cat "$T/rv.bin" > "$T/blob.bin"
truncate -s 131072 "$T/blob.bin"
cat "$T/og.bin" >> "$T/blob.bin"
timeout 30 qemu-system-riscv64 -M virt -m 512M -bios none -kernel "$T/blob.bin" \
  -nographic -serial file:"$T/ser.txt" -monitor none >/dev/null 2>&1 || true
tr -d '\r' < "$T/ser.txt" | sed '/^$/d' > "$T/out"
grep -q 'NaN/0S core PASS' "$T/out" || { cat -v "$T/ser.txt" >&2; fail "a64_test on RV64 core"; }
echo "rv64_core: PASS (kan16_rv.S $(wc -c < "$T/rv.bin") bytes; a64_test checks 1-23 on -M virt RV64)"

#!/bin/sh
# isa_parity_gate.sh - one portable NaN16 self-test on every machine.
#
# src/tests/a64_test.nas is the core conformance guest (ALU, BOOL, flags,
# memory, class ops, branches, calls).  The C oracle, native i386, native
# x86-64 and native AArch64 must all print the same serial bytes.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/isa_parity.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
fail() { echo "isa_parity: FAIL ($*)" >&2; exit 1; }

sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_test.nas > "$T/g.nan" 2> "$T/e" ||
  { cat "$T/e" >&2; fail emit; }

norm() {
  awk '{ sub(/^SPEL/, ""); gsub(/\r/, ""); a[NR] = $0 }
       END { n = NR; while (n > 0 && a[n] == "") n--
             for (i = 1; i <= n; i++) print a[i] }' "$1"
}

# 1. C oracle.
./aarch64/android/nan_cli --img "$T/g.nan" --mem 64 --steps 2000000 \
  --serial > "$T/c.raw" 2>/dev/null || true
norm "$T/c.raw" > "$T/c.out"
grep -q 'NaN/0S core PASS' "$T/c.out" || { cat -v "$T/c.out" >&2; fail "C core"; }
echo "isa_parity: C core PASS"

run_qemu() { # gold qemu serial
  r_gold=$1; r_qemu=$2; r_ser=$3
  r_t="$T/run.$$"
  rm -rf "$r_t"; mkdir -p "$r_t"
  sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD="$r_gold" \
    -v GUEST="$T/g.nan" -v CARTS=/dev/null \
    -v OUTB="$r_t/b" -v OUTG="$r_t/g" > "$r_t/mk.log" 2>&1 ||
    { cat "$r_t/mk.log" >&2; fail "mkimg $r_gold"; }
  cat "$r_t/b" "$r_t/g" > "$r_t/full.img"
  sz=$(wc -c < "$r_t/full.img"); rem=$((sz % 512))
  [ "$rem" -eq 0 ] || dd if=/dev/zero bs=1 count=$((512 - rem)) >> "$r_t/full.img" 2>/dev/null
  sh tools/manifest_build.sh "$r_t/full.img" >/dev/null 2> "$r_t/man.err" ||
    { cat "$r_t/man.err" >&2; fail "manifest"; }
  truncate -s 1474560 "$r_t/floppy.img"
  dd if="$r_t/full.img" of="$r_t/floppy.img" conv=notrunc bs=512 count=2880 status=none
  timeout 10 "$r_qemu" -m 512 \
    -drive format=raw,if=floppy,file="$r_t/floppy.img" \
    -drive format=raw,if=ide,file="$r_t/full.img" \
    -boot a -display none -serial file:"$r_ser" -no-reboot >/dev/null 2>&1 || true
}

if command -v qemu-system-i386 >/dev/null 2>&1; then
  run_qemu src/native/nan16_x86.nan qemu-system-i386 "$T/i.raw"
  norm "$T/i.raw" > "$T/i.out"
  cmp -s "$T/c.out" "$T/i.out" || { diff -u "$T/c.out" "$T/i.out" | head -10 >&2; fail i386; }
  echo "isa_parity: i386 core PASS"
else
  echo "isa_parity: i386 SKIP (no qemu-system-i386)"
fi

if command -v qemu-system-x86_64 >/dev/null 2>&1; then
  run_qemu src/native/nan16_x64.nan qemu-system-x86_64 "$T/x.raw"
  norm "$T/x.raw" > "$T/x.out"
  cmp -s "$T/c.out" "$T/x.out" || { diff -u "$T/c.out" "$T/x.out" | head -10 >&2; fail x64; }
  echo "isa_parity: x64 core PASS"
else
  echo "isa_parity: x64 SKIP (no qemu-system-x86_64)"
fi

if command -v qemu-system-aarch64 >/dev/null 2>&1; then
  A64_CPU=${A64_CPU:-max} A64_MEM=512M TMPDIR="$T" timeout 30 \
    sh tools/a64_run.sh "$T/g.nan" 10 > "$T/a.raw" 2> "$T/a.err" || true
  norm "$T/a.raw" > "$T/a.out"
  cmp -s "$T/c.out" "$T/a.out" || { diff -u "$T/c.out" "$T/a.out" | head -10 >&2; fail A64; }
  echo "isa_parity: A64 core PASS"
else
  echo "isa_parity: A64 SKIP (no qemu-system-aarch64)"
fi

echo "isa_parity: PASS (same a64_test serial on C, i386, x64, A64)"

#!/bin/sh
# build_arch.sh - one image contract, per-architecture core/boot wrappers.
#
#   sh tools/build_arch.sh i386 [OUTDIR]
#   sh tools/build_arch.sh x64  [OUTDIR]
#   sh tools/build_arch.sh rv64 [OUTDIR]   (bring-up blob: core + a64_test)
#   sh tools/build_arch.sh a64  [OUTDIR]   (blocked until the A64 product boot lands)
#
# Every target uses the same 583,581-word guest code, the same core-policy
# word (0x2F8), the same manifest/anchor offsets and the same 16 MiB NPAF
# storage geometry.  Only the native core and boot shim may differ.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
ARCH=${1:-}
OUT=${2:-build/arch/$ARCH}
mkdir -p "$(dirname "$OUT")"
case $ARCH in
  i386)
    sh tools/build.sh
    mkdir -p "$OUT"
    cp build/nan0s.img "$OUT/nan0s-i386.img"
    echo "build_arch: i386 -> $OUT/nan0s-i386.img" ;;
  x64)
    sh tools/build_wasm64.sh "$OUT"
    echo "build_arch: x64 -> $OUT/system64.img" ;;
  rv64)
    # Bring-up blob: kan16_rv.S core (passes the portable a64_test on
    # -M virt RV64, see tools/rv64_core_gate.sh) padded to the guest
    # offset plus the a64_test guest words.  The full product guest
    # still needs the remaining op surface (ports/SVC/FB/timer).
    T="${TMPDIR:-$PWD/tmp}/rvbuild.$$"; mkdir -p "$T"
    trap 'rm -rf "$T"' EXIT INT TERM
    clang --target=riscv64 -march=rv64imafdc -nostdlib -Wl,-Ttext=0x80000000 \
      -o "$T/rv.elf" src/native/kan16_rv.S
    llvm-objcopy -O binary "$T/rv.elf" "$T/rv.bin"
    [ "$(wc -c < "$T/rv.bin")" -le 131072 ] || { echo "build_arch: rv64 core too large" >&2; exit 2; }
    sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_test.nas > "$T/t.nan" 2>/dev/null
    TMPDIR="$T" sh tools/mkimg_nan.sh "$T/t.nan" "$T/og.bin" >/dev/null 2>&1
    mkdir -p "$OUT"
    cat "$T/rv.bin" > "$T/blob.bin"
    truncate -s 131072 "$T/blob.bin"
    cat "$T/og.bin" >> "$T/blob.bin"
    cp "$T/blob.bin" "$OUT/nan0s-rv64-blob.bin"
    echo "build_arch: rv64 bring-up blob -> $OUT/nan0s-rv64-blob.bin (a64_test guest; product guest pending)" ;;
  a64)
    echo "build_arch: A64 product image is blocked: kan16_a64 exists but the" >&2
    echo "build_arch: product boot/ATA/framebuffer/keyboard adapter is not complete." >&2
    exit 2 ;;
  *)
    echo "usage: build_arch.sh i386|x64|rv64|a64 [OUTDIR]" >&2; exit 2 ;;
esac

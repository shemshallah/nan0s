#!/bin/sh
# build_arch.sh - one image contract, per-architecture core/boot wrappers.
#
#   sh tools/build_arch.sh i386 [OUTDIR]
#   sh tools/build_arch.sh x64  [OUTDIR]
#   sh tools/build_arch.sh rv64 [OUTDIR]   (blocked until the RV64 core lands)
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
    echo "build_arch: RV64 image is blocked: no kan16_rv core or boot shim yet." >&2
    echo "build_arch: the portable self-test any new core must pass is src/tests/a64_test.nas." >&2
    echo "build_arch: see riscv/README.md and spec/ARCH_ADAPTERS.md." >&2
    exit 2 ;;
  a64)
    echo "build_arch: A64 product image is blocked: kan16_a64 exists but the" >&2
    echo "build_arch: product boot/ATA/framebuffer/keyboard adapter is not complete." >&2
    exit 2 ;;
  *)
    echo "usage: build_arch.sh i386|x64|rv64|a64 [OUTDIR]" >&2; exit 2 ;;
esac

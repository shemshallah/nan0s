#!/bin/sh
# nanix.sh - the single production launcher for NANIX.
#
# This is the only host shell in the production path: it opens the signed
# product image and starts QEMU.  Everything that runs inside the machine is
# NaN: the native core, the raw-NaN packer/signer output, nixsh and the system
# scripts.  No dd, no awk/gawk, no byte-editing host tools.
#
#   sh tools/nanix.sh            boot the x86-64 product image
#   sh tools/nanix.sh a64        boot the A64 image (blob + virtio disk)
#   NANIX_IMG=... NANIX_FLOPPY=...
set -eu
cd "$(dirname "$0")/.."
ARCH=${1:-x64}
IMG=${NANIX_IMG:-docs/native64/system64.img}
FLOPPY=${NANIX_FLOPPY:-docs/native64/boot64.img}
QEMU_X64=${QEMU_X64:-qemu-system-x86_64}
QEMU_A64=${QEMU_A64:-qemu-system-aarch64}
MEM=${NANIX_MEM:-512}

case $ARCH in
  x64)
    [ -f "$IMG" ] || { echo "nanix: missing $IMG" >&2; exit 1; }
    [ -f "$FLOPPY" ] || { echo "nanix: missing $FLOPPY" >&2; exit 1; }
    command -v "$QEMU_X64" >/dev/null 2>&1 || { echo "nanix: no $QEMU_X64" >&2; exit 1; }
    exec "$QEMU_X64" -m "$MEM" -boot order=a \
      -drive format=raw,if=floppy,file="$FLOPPY" \
      -drive format=raw,if=ide,file="$IMG" \
      -display none -serial stdio -monitor none -no-reboot
    ;;
  a64)
    BLOB=${NANIX_A64_BLOB:-build/a64/blob.bin}
    DISK=${NANIX_DISK:-docs/native64/system64.img}
    [ -f "$BLOB" ] || { echo "nanix: missing $BLOB (make: sh tools/a64_blob.sh)" >&2; exit 1; }
    [ -f "$DISK" ] || { echo "nanix: missing $DISK" >&2; exit 1; }
    command -v "$QEMU_A64" >/dev/null 2>&1 || { echo "nanix: no $QEMU_A64" >&2; exit 1; }
    exec "$QEMU_A64" -M virt -m "$MEM" -cpu max \
      -drive if=none,id=d0,format=raw,file="$DISK" \
      -device virtio-blk-device,drive=d0 \
      -semihosting -nographic -kernel "$BLOB" -monitor none
    ;;
  *) echo "nanix: unknown arch '$ARCH' (x64|a64)" >&2; exit 2 ;;
esac

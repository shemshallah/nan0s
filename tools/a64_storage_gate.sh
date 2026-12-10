#!/bin/sh
# a64_storage_gate.sh - ATA PIO port surface over the A64 virtio block device.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_storage: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_storage.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_storage: FAIL ($*)" >&2; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_storage_test.nas > "$T/t.nan" 2> "$T/e" || { cat "$T/e" >&2; fail emit; }
# 1 MiB disk whose first bytes are the magic the test expects.
dd if=/dev/zero of="$T/disk.img" bs=1024 count=1024 status=none
printf 'NANSTOR1' | dd of="$T/disk.img" bs=1 seek=0 conv=notrunc status=none
A64_DISK="$T/disk.img" A64_CPU=${A64_CPU:-max} A64_MEM=512M TMPDIR="$T" \
  timeout 40 sh tools/a64_run.sh "$T/t.nan" 30 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "P" ] || { echo "got: $got" >&2; cat -v "$T/out" >&2; fail "ATA read/write"; }
printf '%s\n' "$got"
echo "a64_storage: PASS (virtio-blk: sector 0 magic read, sector 3 write + read-back)"

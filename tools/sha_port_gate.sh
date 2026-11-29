#!/bin/sh
# sha_port_gate.sh - prove the core's SHA-256 guest service (0x4E16..0x4E1A).
# The service scratch is at 64 MiB, so this VM runs with -m 128.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/sha_port_gate.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

QEMU=${QEMU:-qemu-system-i386}
command -v "$QEMU" >/dev/null 2>&1 || {
  echo "sha_port_gate: SKIP ($QEMU absent)"; exit 0; }

EXPECT=DC1114CD074914BD872CC1F9A23EC910EA2203BC79779AB2E17DA25782A624FC

gawk -f tools/nmk.awk -v CMD=emit src/tests/sha_port_test.nas > "$T/g.nan" 2> "$T/asm.err" ||
  { echo "sha_port_gate: FAIL (assemble)" >&2; cat "$T/asm.err" >&2; exit 1; }
NAN0S_IMG="$T/img" NAN0S_GUEST="$T/g.nan" TMPDIR="$T/mk" sh tools/mkall.sh \
  > "$T/mk.out" 2> "$T/mk.err" ||
  { echo "sha_port_gate: FAIL (mkall)" >&2; cat "$T/mk.err" >&2; exit 1; }
truncate -s 1474560 "$T/floppy.img"
dd if="$T/img" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none

rm -f "$T/serial.txt"
"$QEMU" -m 128 \
  -drive format=raw,if=floppy,file="$T/floppy.img" \
  -drive format=raw,if=ide,file="$T/img" \
  -boot a -display none -serial file:"$T/serial.txt" -no-reboot \
  >/dev/null 2>&1 &
qp=$!
for i in $(seq 1 30); do
  grep -aqE '^[0-9A-F]{64}$' "$T/serial.txt" 2>/dev/null && break
  kill -0 "$qp" 2>/dev/null || break
  sleep 1
done
kill "$qp" 2>/dev/null || true
wait "$qp" 2>/dev/null || true
GOT=$(tr -d '\0\r\n' < "$T/serial.txt" | head -c 64)
[ "$GOT" = "$EXPECT" ] ||
  { echo "sha_port_gate: FAIL (got ${GOT:-nothing})" >&2; exit 1; }
echo "sha_port_gate: PASS (SHA-256 of 61 62 63 00)"

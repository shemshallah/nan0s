#!/bin/sh
# nanbuild_direct_gate.sh - direct R2 full-image replication gate.
#
# Boots a small signed builder guest on the primary master.  The builder
# reads the real signed product image from the primary slave, writes it back
# onto the primary master, verifies every sector, and prints NANBUILD OK.
# No GUI, keyboard, or shell is involved.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/nanbuild_direct.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

QEMU=${QEMU:-qemu-system-i386}
command -v "$QEMU" >/dev/null 2>&1 || {
  echo "nanbuild_direct: SKIP (no $QEMU)"; exit 0; }
[ -s build/nan0s.img ] || { echo "nanbuild_direct: FAIL (no product image)" >&2; exit 1; }

fail() { echo "nanbuild_direct: FAIL: $*" >&2; exit 1; }
PSZ=$(stat -c %s build/nan0s.img)

# Builder guest and signed builder image.
sh tools/nasm0_nan.sh -v CMD=emit src/tests/nanbuild_direct.nas \
  > "$T/direct.nan" 2> "$T/nmk.err" || { cat "$T/nmk.err" >&2; fail "nmk"; }
sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x86.nan \
  -v GUEST="$T/direct.nan" -v CARTS=/dev/null \
  -v OUTB="$T/b.bin" -v OUTG="$T/g.bin" 2> "$T/mk.err" ||
  { cat "$T/mk.err" >&2; fail "mkimg"; }
cat "$T/b.bin" "$T/g.bin" > "$T/builder.img"
sz=$(wc -c < "$T/builder.img"); rem=$((sz % 512))
[ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$T/builder.img"
OTS_MASTER=tools/ots_dev_seed.hex sh tools/manifest_build.sh "$T/builder.img" \
  > "$T/man.out" 2> "$T/man.err" || { cat "$T/man.err" >&2; fail "manifest"; }
truncate -s "$PSZ" "$T/builder.img"
head -c 1474560 "$T/builder.img" > "$T/floppy.img"
cp "$T/builder.img" "$T/master.img"
cp build/nan0s.img "$T/product.img"

rm -f "$T/ser"
"$QEMU" -m 512 -boot order=a \
  -drive format=raw,if=floppy,file="$T/floppy.img" \
  -drive format=raw,if=ide,index=0,file="$T/master.img" \
  -drive format=raw,if=ide,index=1,file="$T/product.img" \
  -display none -serial "file:$T/ser" -no-reboot >/dev/null 2>&1 &
qp=$!
i=0
while [ "$i" -lt 420 ]; do
  grep -aq 'NANBUILD OK\|NANBUILD FAIL' "$T/ser" 2>/dev/null && break
  kill -0 "$qp" 2>/dev/null || break
  sleep 1; i=$((i+1))
done
kill "$qp" 2>/dev/null || true
wait "$qp" 2>/dev/null || true

grep -aq 'NANBUILD OK' "$T/ser" ||
  { tail -c 500 "$T/ser" | cat -v >&2; fail "builder did not report NANBUILD OK"; }
[ "$(stat -c %s "$T/master.img")" -eq "$PSZ" ] || fail "master size changed"
cmp -s "$T/master.img" "$T/product.img" ||
  fail "replicated master differs from product"
echo "nanbuild_direct: PASS ($((PSZ / 512)) sectors, $PSZ bytes, full product image exact)"

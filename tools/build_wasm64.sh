#!/bin/sh
# Native x86-64 product image; no S1 runtime or guest mailbox.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
OUT=${1:-docs/native64}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
NATIVE64_PS2_POLL=1 GUI_W=${WASM64_GUI_W:-1024} GUI_H=${WASM64_GUI_H:-768} gawk -f tools/nmk.awk -v CMD=emit src/gui/gui_sched_boot.nas > "$T/gui.nan" 2> "$T/emit.err" || { cat "$T/emit.err"; exit 1; }
cat "$T/emit.err"
WORDS=$(sed -n 's/^words //p' "$T/emit.err")
[ "$WORDS" -gt 0 ] && [ "$WORDS" -lt 4000000 ]
gawk -f tools/mkimg.awk -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
  -v GUEST="$T/gui.nan" -v CARTS=/dev/null -v OUTB="$T/boot.bin" -v OUTG="$T/guest.bin"
cat "$T/boot.bin" "$T/guest.bin" > "$T/system.img"
sz=$(wc -c < "$T/system.img")
truncate -s $(((sz + 511) / 512 * 512)) "$T/system.img"
# Do not overlap the native storage snapshot at LBA 16384.
[ "$(wc -c < "$T/system.img")" -le 8388608 ]
sh tools/manifest_build.sh "$T/system.img"
truncate -s 16777216 "$T/system.img"
cp "$T/system.img" "$OUT/system64.img"
dd if="$OUT/system64.img" of="$OUT/boot64.img" bs=512 count=2880 status=none
test "$(od -An -tx1 -j510 -N2 "$OUT/boot64.img" | tr -d ' \n')" = 55aa
sha256sum "$OUT"/boot64.img "$OUT"/system64.img

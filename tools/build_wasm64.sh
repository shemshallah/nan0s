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
GUI_W=${WASM64_GUI_W:-1024} GUI_H=${WASM64_GUI_H:-768} GUI_RAMFS=${WASM64_RAMFS:-0} GUI_TERM_OVERLAY=${WASM64_TERM_OVERLAY:-0} sh tools/nasm0_nan.sh -v CMD=emit src/gui/gui_sched_boot.nas > "$T/gui_base.nan" 2> "$T/emit.err" || { cat "$T/emit.err"; exit 1; }
cat "$T/emit.err"
WORDS=$(sed -n 's/^words //p' "$T/emit.err")
# One guest code stream; the per-image core policy word is set in NaN after
# packing (tools/cfgpatch.sh), before the manifest is signed.
[ "$WORDS" -gt 0 ] && [ "$WORDS" -lt 4000000 ]
sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
  -v GUEST="$T/gui_base.nan" -v CARTS=/dev/null -v OUTB="$T/boot.bin" -v OUTG="$T/guest_raw.bin"
sh tools/cfgpatch.sh "$T/guest_raw.bin" 3 "$T/guest.bin"
cat "$T/boot.bin" "$T/guest.bin" > "$T/system.img"
sz=$(wc -c < "$T/system.img")
truncate -s $(((sz + 511) / 512 * 512)) "$T/system.img"
# Do not overlap the native storage snapshot at LBA 16384.
[ "$(wc -c < "$T/system.img")" -le 8388608 ]
sh tools/manifest_build.sh "$T/system.img"
# The native product reserves 16 MiB so the NPAF snapshot at LBA 16384 is
# addressable.  The browser build uses a RAM-only store and needs only the
# populated image; keeping it compact cuts both download and wasm memory.
if [ "${WASM64_COMPACT:-0}" != 1 ]; then
  truncate -s 16777216 "$T/system.img"
fi
cp "$T/system.img" "$OUT/system64.img"
head -c 1474560 "$OUT/system64.img" > "$OUT/boot64.img"
test "$(od -An -tx1 -j510 -N2 "$OUT/boot64.img" | tr -d ' \n')" = 55aa
# Publish a deterministic gzip as well.  The disk is mostly zero padding and
# compresses by more than 20x, which is the difference between a usable mobile
# first load and a 16 MiB wait.
gzip -9 -n -c "$OUT/system64.img" > "$OUT/system64.img.gz"
sha256sum "$OUT"/boot64.img "$OUT"/system64.img
wc -c "$OUT"/system64.img "$OUT"/system64.img.gz

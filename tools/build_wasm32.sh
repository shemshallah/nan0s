#!/bin/sh
# Fast browser image: the same raw NaN16 guest on the 32-bit native core.
#
# v86's 32-bit JIT executes this core several times faster than its long-mode
# path.  The x86-64 image remains the native product and is still available
# with ?arch=x64; this build is the default Pages boot because it reaches the
# same 640x480 desktop without a 40+ second long-mode wait on a phone.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
OUT=${1:-docs/native64}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
GUI_W=${WASM64_GUI_W:-640}
GUI_H=${WASM64_GUI_H:-480}
GUI_RAMFS=${WASM64_RAMFS:-1}
GUI_W="$GUI_W" GUI_H="$GUI_H" GUI_RAMFS="$GUI_RAMFS" GUI_TERM_OVERLAY=0 \
  sh tools/nasm0_nan.sh -v CMD=emit src/gui/gui_sched_boot.nas > "$T/gui_base.nan" 2> "$T/emit.err" || { cat "$T/emit.err"; exit 1; }
cat "$T/emit.err"
WORDS=$(sed -n 's/^words //p' "$T/emit.err")
# Browser x86 policy: KEYQ/IRQ keyboard, native glyph fast path.
sh tools/guest_cfg.sh "$T/gui_base.nan" 2 "$T/gui.nan"
[ "$WORDS" -gt 0 ] && [ "$WORDS" -lt 4000000 ]
sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x86.nan \
  -v GUEST="$T/gui.nan" -v CARTS=/dev/null -v OUTB="$T/boot.bin" -v OUTG="$T/guest.bin"
cat "$T/boot.bin" "$T/guest.bin" > "$T/system.img"
sz=$(wc -c < "$T/system.img")
truncate -s $(((sz + 511) / 512 * 512)) "$T/system.img"
# The browser build has no disk snapshot; keep only populated guest bytes.
sh tools/manifest_build.sh "$T/system.img"
cp "$T/system.img" "$OUT/system32.img"
gzip -9 -n -c "$OUT/system32.img" > "$OUT/system32.img.gz"
sha256sum "$OUT"/system32.img
wc -c "$OUT"/system32.img "$OUT"/system32.img.gz

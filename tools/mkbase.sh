#!/bin/sh
# tools/mkbase.sh - build x86/build/base.img and src/vm/nanvm0.nan.
#
# The image is assembled from the scaffold binaries with the NaN dd engine;
# the hex/offset listing is emitted by src/nan/nhexdump_run.nan.  No host
# gawk, xxd or dd is used.
set -e
cd "$(dirname "$0")/.."
export LC_ALL=C
mkdir -p x86/build
B=x86/scaffold/boot0.bin
V=x86/scaffold/nanvm0.bin
[ -f "$B" ] || { echo "mkbase: missing $B" >&2; exit 1; }
[ -f "$V" ] || { echo "mkbase: missing $V" >&2; exit 1; }
KEYFILE=build/mkbase.key
KEY=$( { sha256sum "$B" "$V" src/nan/nhexdump_run.nan tools/nhexdump.sh 2>/dev/null |
         sed 's/ .*//'; } | sha256sum | { read h _; printf '%s\n' "$h"; } )
if [ "${MKBASE_FORCE:-0}" != 1 ] && [ -s x86/build/base.img ] &&
   [ -s src/vm/nanvm0.nan ] && [ "$(cat "$KEYFILE" 2>/dev/null)" = "$KEY" ]; then
  echo "mkbase: cached -> x86/build/base.img, src/vm/nanvm0.nan"
  exit 0
fi
NB=$(wc -c < "$B")
NV=$(wc -c < "$V")
[ "$NB" -le 510 ] || { echo "mkbase: boot0.bin is $NB bytes, overruns 55 AA at 510/511" >&2; exit 1; }
[ "$NV" -le 1536 ] || { echo "mkbase: nanvm0.bin is $NV bytes, the mkbase limit is 1536" >&2; exit 1; }
[ $((512 + NV)) -le 1474560 ] || { echo "mkbase: nanvm0.bin overruns the floppy" >&2; exit 1; }

TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/mkbase.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

sh tools/dd_nan.sh if=/dev/zero of="$T/base.img" bs=1474560 count=1 status=none
sh tools/dd_nan.sh if="$B" of="$T/base.img" bs=1 count="$NB" seek=0 conv=notrunc status=none
printf '\125\252' > "$T/sig.bin"
sh tools/dd_nan.sh if="$T/sig.bin" of="$T/base.img" bs=1 count=2 seek=510 conv=notrunc status=none
sh tools/dd_nan.sh if="$V" of="$T/base.img" bs=1 count="$NV" seek=512 conv=notrunc status=none
[ "$(wc -c < "$T/base.img")" -eq 1474560 ] || { echo "mkbase: wrong image size" >&2; exit 1; }
mv "$T/base.img" x86/build/base.img

sh tools/nhexdump.sh "$V" src/vm/nanvm0.nan
mkdir -p build
printf '%s\n' "$KEY" > "$KEYFILE"
echo "mkbase: $NB boot bytes + $NV nanvm0 bytes -> x86/build/base.img, src/vm/nanvm0.nan"

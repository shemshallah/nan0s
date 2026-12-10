#!/bin/sh
# cfgpatch.sh GUEST.bin POLICY OUT.bin - set the core-policy word (760) in a
# packed guest image.  The patch is NaN (src/nan/cfgpatchN_run.nan): one STB
# into the 8-byte-per-word image stream.  No sed, awk, dd or printf.
set -eu
cd "$(dirname "$0")/.."
[ $# -eq 3 ] || { echo "usage: cfgpatch.sh GUEST.bin POLICY OUT.bin" >&2; exit 2; }
G=$1; P=$2; O=$3
IMG=src/nan/cfgpatch$P\_run.nan
[ -f "$G" ] || { echo "cfgpatch: missing $G" >&2; exit 1; }
[ -f "$IMG" ] || { echo "cfgpatch: missing $IMG" >&2; exit 1; }
N=$(wc -c < "$G")
./aarch64/android/nan_cli --img "$IMG" --mem 128 \
  --load-bytes "0x400000:$G" --steps 100000 --serial \
  --dump-bytes "0x400000:$N:$O" > /dev/null 2>&1
[ "$(wc -c < "$O")" -eq "$N" ] || { echo "cfgpatch: wrong size" >&2; exit 1; }

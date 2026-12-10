#!/bin/sh
# guest_cfg.sh IN.nan VALUE OUT.nan - patch the per-image core policy word.
#
# The guest code is architecture-neutral; word 0x2F8 (line 762 of the emitted
# text, after the one header comment) carries the core policy:
# bit0 polled i8042 keyboard, bit1 native 7x11 glyph draw.  x86 images use 0,
# x64 images use 3.  Pure sh: head/printf/tail, no awk.
set -eu
cd "$(dirname "$0")/.."
[ $# -eq 3 ] || { echo "usage: guest_cfg.sh IN.nan VALUE OUT.nan" >&2; exit 2; }
IN=$1; VAL=$2; OUT=$3
case $VAL in ''|*[!0-9]*) echo "guest_cfg: bad value" >&2; exit 2 ;; esac
[ -f "$IN" ] || { echo "guest_cfg: missing $IN" >&2; exit 2; }
LINE=762
CUR=$(sed -n "${LINE}p" "$IN")
case $CUR in
  7FF8_00000002_F87F) ;;
  *) echo "guest_cfg: core_cfg word layout changed ($CUR)" >&2; exit 1 ;;
esac
{
  sed -n "1,$((LINE - 1))p" "$IN"
  printf '7FF8_%08X_F87F\n' "$VAL"
  sed -n "$((LINE + 1)),\$p" "$IN"
} > "$OUT"

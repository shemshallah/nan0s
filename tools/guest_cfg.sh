#!/bin/sh
# guest_cfg.sh IN.nan VALUE OUT.nan - patch the per-image core policy word.
#
# The guest code is architecture-neutral; word 0x2F8 carries the core policy:
# bit0 polled i8042 keyboard, bit1 native 7x11 glyph draw.  x86 images use 0
# (IRQ + per-pixel glyph), x64 images use 3 (poll + fast glyph).
set -eu
cd "$(dirname "$0")/.."
[ $# -eq 3 ] || { echo "usage: guest_cfg.sh IN.nan VALUE OUT.nan" >&2; exit 2; }
IN=$1; VAL=$2; OUT=$3
case $VAL in ''|*[!0-9]*) echo "guest_cfg: bad value" >&2; exit 2 ;; esac
[ -f "$IN" ] || { echo "guest_cfg: missing $IN" >&2; exit 2; }
awk -v idx=760 -v val="$VAL" '
  /^[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]_/ {
    if (w == idx) {
      if ($0 != "7FF8_00000000_F87F") {
        print "guest_cfg: core_cfg word layout changed" > "/dev/stderr"
        exit 1
      }
      printf "7FF8_%08X_F87F\n", val
    } else print
    w++
    next
  }
  { print }
' "$IN" > "$OUT"

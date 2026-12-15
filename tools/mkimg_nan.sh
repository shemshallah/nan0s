#!/bin/sh
# mkimg_nan.sh - pack a .nan guest with the NaN-native mkimg runner.
#
#   mkimg_nan.sh [--gold GOLD.hex] [--boot OUTB] GUEST.nan OUTG.bin
#
# No gawk, xxd, dd or host image assembler.  The guest is loaded at byte
# 0x400000; optional gold hex is loaded at byte 0x4400000.  A count pass
# reads LMAX from word 0xF0909, then the pack pass dumps exactly 8*LMAX
# guest bytes.  Boot output is 66,048 bytes.
set -eu
cd "$(dirname "$0")/.."
[ $# -ge 2 ] || { echo "usage: mkimg_nan.sh [--gold GOLD] [--boot OUTB] GUEST.nan OUTG.bin" >&2; exit 2; }
CLI=${NAN_CLI:-./aarch64/android/nan_cli}
IMG=${MKIMG_CLI_NAN:-src/nan/mkimg_cli_run.nan}
STEPS=${MKIMG_STEPS:-2000000000}
MEM=${MKIMG_MEM:-512}
GOLD=
BOOT=
while [ $# -gt 0 ]; do
  case "$1" in
    --gold) [ $# -ge 2 ] || { echo "mkimg_nan: --gold needs a file" >&2; exit 2; }; GOLD=$2; shift 2 ;;
    --boot) [ $# -ge 2 ] || { echo "mkimg_nan: --boot needs a file" >&2; exit 2; }; BOOT=$2; shift 2 ;;
    --) shift; break ;;
    -*) echo "mkimg_nan: unknown option $1" >&2; exit 2 ;;
    *) break ;;
  esac
done
[ $# -eq 2 ] || { echo "usage: mkimg_nan.sh [--gold GOLD] [--boot OUTB] GUEST.nan OUTG.bin" >&2; exit 2; }
GUEST=$1; OUTG=$2
[ -x "$CLI" ] || { echo "mkimg_nan: missing $CLI" >&2; exit 1; }
[ -f "$IMG" ] || { echo "mkimg_nan: missing $IMG" >&2; exit 1; }
[ -f "$GUEST" ] || { echo "mkimg_nan: missing $GUEST" >&2; exit 1; }
[ -z "$GOLD" ] || [ -f "$GOLD" ] || { echo "mkimg_nan: missing $GOLD" >&2; exit 1; }

T="${TMPDIR:-$PWD/tmp}/mkimg_nan.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
LOAD="--load-bytes 0x400000:$GUEST"
[ -z "$GOLD" ] || LOAD="$LOAD --load-bytes 0x4400000:$GOLD"
BOOTARG=
[ -z "$BOOT" ] || BOOTARG="--dump-bytes 0x6400000:66048:$T/boot.bin"

# Count pass: prints P then the LMAX word through --peek.
"$CLI" --img "$IMG" --mem "$MEM" $LOAD --steps "$STEPS" --serial \
  $BOOTARG --peek 0xF0909:1 > "$T/count.out" 2> "$T/count.err" || true
grep -qx 'P' "$T/count.out" || {
  echo "mkimg_nan: packer failed" >&2
  tail -3 "$T/count.err" >&2
  exit 1
}
lhex=$(tail -n 1 "$T/count.out" | tr -d '\r')
case "$lhex" in
  [0-9A-Fa-f]*) ;;
  *) echo "mkimg_nan: no LMAX ($lhex)" >&2; exit 1 ;;
esac
LMAX=$((0x$lhex))
[ "$LMAX" -ge 1 ] && [ "$LMAX" -le 8000000 ] || {
  echo "mkimg_nan: bad LMAX $LMAX" >&2; exit 1; }
GBYTES=$((LMAX * 8))

# Pack pass: dump the guest region at byte 0xA800000.
"$CLI" --img "$IMG" --mem "$MEM" $LOAD --steps "$STEPS" \
  --dump-bytes "0xA800000:$GBYTES:$T/guest.bin" > /dev/null 2> "$T/pack.err" || true
[ -s "$T/guest.bin" ] || {
  echo "mkimg_nan: guest dump failed" >&2
  tail -3 "$T/pack.err" >&2
  exit 1
}
[ "$(wc -c < "$T/guest.bin")" -eq "$GBYTES" ] || {
  echo "mkimg_nan: wrong guest size" >&2; exit 1; }
cp "$T/guest.bin" "$OUTG"
if [ -n "$BOOT" ]; then
  [ -s "$T/boot.bin" ] || { echo "mkimg_nan: boot dump failed" >&2; exit 1; }
  [ "$(wc -c < "$T/boot.bin")" -eq 66048 ] || {
    echo "mkimg_nan: wrong boot size" >&2; exit 1; }
  cp "$T/boot.bin" "$BOOT"
fi

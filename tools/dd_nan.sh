#!/bin/sh
# dd_nan.sh - host dd-shaped front end for the NaN-native byte engine.
#
#   sh tools/dd_nan.sh if=FILE of=FILE [bs=N] [count=N] [status=none]
#   sh tools/dd_nan.sh if=/dev/zero of=FILE bs=N count=N [status=none]
#
# The copy/zero-fill loop runs in src/nan/dd_nan_run.nan; no host dd and no
# host byte loop.  Input and output are limited to the 64 MiB engine window
# per invocation.  Use the native image tools for larger streams.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
IF=; OF=; BS=1; COUNT=; STATUS=1; SKIP=0; SEEK=0; NOTRUNC=0; APPEND=0
for a in "$@"; do
  case $a in
    if=*) IF=${a#if=} ;;
    of=*) OF=${a#of=} ;;
    bs=*) BS=${a#bs=} ;;
    count=*) COUNT=${a#count=} ;;
    skip=*) SKIP=${a#skip=} ;;
    seek=*) SEEK=${a#seek=} ;;
    conv=notrunc) NOTRUNC=1 ;;
    conv=*) : ;;
    append) APPEND=1 ;;
    status=none) STATUS=0 ;;
    status=progress) ;;
    *) echo "dd_nan: unsupported argument $a" >&2; exit 2 ;;
  esac
done
[ -n "$IF" ] && [ -n "$OF" ] || { echo "dd_nan: if= and of= required" >&2; exit 2; }
case $BS in ''|*[!0-9]*) echo "dd_nan: bad bs" >&2; exit 2 ;; esac
[ "$BS" -gt 0 ] || { echo "dd_nan: bs must be positive" >&2; exit 2; }
case $SKIP$SEEK in ''|*[!0-9]*) echo "dd_nan: bad skip/seek" >&2; exit 2 ;; esac
[ -x ./aarch64/android/nan_cli ] || { echo "dd_nan: missing nan_cli" >&2; exit 2; }
[ -f src/nan/dd_nan_run.nan ] || { echo "dd_nan: missing engine image" >&2; exit 2; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/dd_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

mode=0
load=
src_off=$SKIP
dst_off=$SEEK
if [ "$IF" = /dev/zero ]; then
  mode=1
  [ -n "$COUNT" ] || { echo "dd_nan: count required for /dev/zero" >&2; exit 2; }
  len=$((BS * COUNT))
  src_off=0
else
  [ -f "$IF" ] || { echo "dd_nan: missing $IF" >&2; exit 2; }
  size=$(wc -c < "$IF")
  [ "$src_off" -le "$size" ] || { echo "dd_nan: skip beyond input" >&2; exit 2; }
  if [ -n "$COUNT" ]; then want=$((BS * COUNT)); else want=$((size - src_off)); fi
  len=$want
  [ "$len" -gt $((size - src_off)) ] && len=$((size - src_off))
  load="--load-bytes 0x400000:$IF"
fi
[ "$APPEND" = 1 ] && dst_off=$(wc -c < "$OF" 2>/dev/null || printf 0)
if [ "$NOTRUNC" = 1 ]; then
  [ -f "$OF" ] || : > "$OF"
else
  : > "$OF"
fi
[ "$dst_off" -le 67108864 ] && [ "$len" -le 67108864 ] &&
  [ $((dst_off + len)) -le 67108864 ] || {
  echo "dd_nan: output window exceeds 64 MiB" >&2; exit 2; }

put32() {
  n=$1
  printf "\\$(printf '%03o' $((n & 255)))\\$(printf '%03o' $(((n >> 8) & 255)))\\$(printf '%03o' $(((n >> 16) & 255)))\\$(printf '%03o' $(((n >> 24) & 255)))"
}
{ put32 "$mode"; put32 "$len"; put32 "$src_off"; put32 "$dst_off"; } > "$T/params.bin"

./aarch64/android/nan_cli --img src/nan/dd_nan_run.nan --mem 256 \
  --load-bytes "0x40E0:$T/params.bin" $load \
  --dump-bytes "0x$(printf '%X' $((0x8000000 + dst_off))):$len:$OF:$dst_off$( [ "$NOTRUNC" = 1 ] && printf :1 )" \
  --steps 500000000 >/dev/null 2>"$T/err" || true
[ -f "$OF" ] || { echo "dd_nan: engine failed" >&2; tail -2 "$T/err" >&2; exit 1; }
got=$(wc -c < "$OF")
need=$((dst_off + len))
[ "$got" -ge "$need" ] || { echo "dd_nan: wrong size $got (want >= $need)" >&2; exit 1; }
[ "$STATUS" = 0 ] || printf '%s bytes copied\n' "$len" >&2

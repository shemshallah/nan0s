#!/bin/sh
# nhexdump.sh IN OUT - NaN-native binary -> hex/offset text.
#
# Emits the mkbase nanvm0.nan layout; the byte loop runs in
# src/nan/nhexdump_run.nan.  Input is limited to the 64 MiB engine window.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
[ $# -eq 2 ] || { echo "usage: nhexdump.sh IN OUT" >&2; exit 2; }
IN=$1; OUT=$2
[ -f "$IN" ] || { echo "nhexdump: missing $IN" >&2; exit 2; }
[ -x ./aarch64/android/nan_cli ] || { echo "nhexdump: missing nan_cli" >&2; exit 2; }
[ -f src/nan/nhexdump_run.nan ] || { echo "nhexdump: missing engine" >&2; exit 2; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nhexdump.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
N=$(wc -c < "$IN")
put32() {
  n=$1
  printf "\\$(printf '%03o' $((n & 255)))\\$(printf '%03o' $(((n >> 8) & 255)))\\$(printf '%03o' $(((n >> 16) & 255)))\\$(printf '%03o' $(((n >> 24) & 255)))"
}
{ put32 "$N"; } > "$T/params.bin"
# 103-byte header plus 3*bytes+10 per row.  The row count is known from N,
# so one engine run emits metadata and the exact text.
ROWS=$(( (N + 15) / 16 ))
if [ "$N" -eq 0 ]; then
  M=103
else
  LAST=$(( N - (ROWS - 1) * 16 ))
  M=$(( 103 + (ROWS - 1) * 58 + 3 * LAST + 10 ))
fi
./aarch64/android/nan_cli --img src/nan/nhexdump_run.nan --mem 256 \
  --load-bytes "0x400000:$IN" \
  --load-bytes "0x20000:$T/params.bin" \
  --dump-bytes "0x20010:4:$T/len.bin" \
  --dump-bytes "0x1000000:$M:$OUT" \
  --steps 500000000 --serial > "$T/serial" 2> "$T/err" || true
grep -qx P "$T/serial" || {
  cat -v "$T/serial" >&2
  tail -2 "$T/err" >&2
  echo "nhexdump: engine failed" >&2; exit 1; }
M2=$(od -An -tu4 "$T/len.bin" | tr -d ' \n')
case $M2 in ''|*[!0-9]*) echo "nhexdump: bad length" >&2; exit 1 ;; esac
[ "$M2" -eq "$M" ] || { echo "nhexdump: length $M2 != predicted $M" >&2; exit 1; }
[ -f "$OUT" ] || { echo "nhexdump: no output" >&2; exit 1; }
[ "$(wc -c < "$OUT")" -eq "$M" ] || { echo "nhexdump: wrong size" >&2; exit 1; }

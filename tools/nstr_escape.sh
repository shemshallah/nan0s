#!/bin/sh
# nstr_escape.sh IN OUT - NaN-native text escaper for .str embedding.
#
# Backslashes and double quotes are escaped; newlines pass through.  The
# byte loop runs in src/nan/nstr_escape_run.nan.  Input is limited to the
# 64 MiB engine window.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
[ $# -eq 2 ] || { echo "usage: nstr_escape.sh IN OUT" >&2; exit 2; }
IN=$1; OUT=$2
[ -f "$IN" ] || { echo "nstr_escape: missing $IN" >&2; exit 2; }
[ -x ./aarch64/android/nan_cli ] || { echo "nstr_escape: missing nan_cli" >&2; exit 2; }
[ -f src/nan/nstr_escape_run.nan ] || { echo "nstr_escape: missing engine" >&2; exit 2; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nstr_escape.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

N=$(wc -c < "$IN")
put32() {
  n=$1
  printf "\\$(printf '%03o' $((n & 255)))\\$(printf '%03o' $(((n >> 8) & 255)))\\$(printf '%03o' $(((n >> 16) & 255)))\\$(printf '%03o' $(((n >> 24) & 255)))"
}
{ put32 "$N"; } > "$T/params.bin"

# Worst case escapes every byte, so dump 2*N and trim to the exact length
# reported by the engine in the same run.
MMAX=$((2 * N))
./aarch64/android/nan_cli --img src/nan/nstr_escape_run.nan --mem 256 \
  --load-bytes "0x400000:$IN" \
  --load-bytes "0x20000:$T/params.bin" \
  --dump-bytes "0x20010:4:$T/len.bin" \
  --dump-bytes "0x1000000:$MMAX:$OUT" \
  --steps 500000000 --serial > "$T/serial" 2> "$T/err" || true
grep -qx P "$T/serial" || {
  cat -v "$T/serial" >&2
  tail -2 "$T/err" >&2
  echo "nstr_escape: engine failed" >&2; exit 1; }
M=$(od -An -tu4 "$T/len.bin" | tr -d ' \n')
case $M in ''|*[!0-9]*) echo "nstr_escape: bad length" >&2; exit 1 ;; esac
[ "$M" -le "$MMAX" ] || { echo "nstr_escape: output exceeds window" >&2; exit 1; }
[ -f "$OUT" ] || { echo "nstr_escape: no output" >&2; exit 1; }
truncate -s "$M" "$OUT"
[ "$(wc -c < "$OUT")" -eq "$M" ] || {
  echo "nstr_escape: wrong output size" >&2; exit 1; }

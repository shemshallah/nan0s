#!/bin/sh
# nmkfs_nan.sh - NaN-native .include flatten + NaNFS image builder.
#
#   sh tools/nmkfs_nan.sh SRC.nas OUT.img
#
# The host only expands .include paths and moves bytes.  Comment stripping,
# whitespace trimming, text packing and the NaNFS image layout run in
# src/nan/nmkfs_cli_run.nan (nflat.nas + nmkfs.nas).  No host awk.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nmkfs_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nmkfs_nan: $*" >&2; exit 1; }

[ $# -eq 2 ] || fail "usage: nmkfs_nan.sh SRC.nas OUT.img"
SRC=$1; OUT=$2
[ -f "$SRC" ] || fail "missing $SRC"
[ -x ./aarch64/android/nan_cli ] || fail "missing nan_cli"
[ -f src/nan/nmkfs_cli_run.nan ] || fail "missing nmkfs_cli_run.nan"

flat() # $1 = source path
{
  _f=$1
  _d=$(dirname "$_f")
  while IFS= read -r _line || [ -n "$_line" ]; do
    _t=${_line#"${_line%%[! 	]*}"}
    case $_t in
      .include[!A-Za-z0-9_]*|.include)
        _p=${_t#.include}
        _p=${_p#*\"}
        _p=${_p%%\"*}
        [ -n "$_p" ] || fail "bad .include in $_f: $_t"
        case $_p in
          /*) ( flat "$_p" ) ;;
          *) ( flat "$_d/$_p" ) ;;
        esac ;;
      *) printf '%s\n' "$_line" ;;
    esac
  done < "$_f"
}
flat "$SRC" > "$T/flat.raw"
[ -s "$T/flat.raw" ] || fail "empty source after flattening"
N=$(wc -c < "$T/flat.raw")

put32() {
  n=$1
  printf "\\$(printf '%03o' $((n & 255)))\\$(printf '%03o' $(((n >> 8) & 255)))\\$(printf '%03o' $(((n >> 16) & 255)))\\$(printf '%03o' $(((n >> 24) & 255)))"
}
{ put32 "$N"; } > "$T/params.bin"

# One engine run.  nflat drops comments before nmkfs packs, so the host
# source length is only an upper bound; dump that window, then trim to the
# exact image length the guest reports.
NW=$(( (N + 3) / 4 + 1 ))
ND=$(( (NW + 63) / 64 ))
NBM=1
while :; do
  NB=$((1 + NBM + ND))
  [ $((NB % 2)) -eq 0 ] || NB=$((NB + 1))
  Q=$(( (NB + 63) / 64 ))
  [ "$Q" -eq "$NBM" ] && break
  NBM=$Q
done
MMAX=$((NB * 256))

./aarch64/android/nan_cli --img src/nan/nmkfs_cli_run.nan --mem 256 \
  --load-bytes "0x400000:$T/flat.raw" \
  --load-bytes "0x20000:$T/params.bin" \
  --dump-bytes "0x20010:4:$T/len.bin" \
  --dump-bytes "0x200000:$MMAX:$OUT" \
  --steps 500000000 --serial > "$T/serial" 2> "$T/err" || true
grep -qx P "$T/serial" || {
  cat -v "$T/serial" >&2
  tail -2 "$T/err" >&2
  fail "engine failed"; }

M=$(od -An -tu4 "$T/len.bin" | tr -d ' \n')
case $M in ''|*[!0-9]*) fail "bad image length" ;; esac
[ "$M" -gt 0 ] || fail "zero image length"
[ "$M" -le "$MMAX" ] || fail "image length $M exceeds window $MMAX"
truncate -s "$M" "$OUT"
[ "$(wc -c < "$OUT")" -eq "$M" ] || fail "wrong output size"
echo "nmkfs_nan: $N source bytes -> $M image bytes"

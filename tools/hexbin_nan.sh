#!/bin/sh
# hexbin_nan.sh HEX LEN OUT - NaN hex text -> binary bytes.
set -eu
cd "$(dirname "$0")/.."
[ $# -eq 3 ] || { echo "usage: hexbin_nan.sh HEX LEN OUT" >&2; exit 2; }
H=$1; N=$2; OUT=$3
CLI=${NAN_CLI:-./aarch64/android/nan_cli}; IMG=${HEXBIN_NAN:-src/nan/hexbin_run.nan}
T="${TMPDIR:-$PWD/tmp}/hexbin_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
printf '%s\n' "$H" > "$T/h.txt"
"$CLI" --img "$IMG" --mem 64 --load-bytes 0x400000:"$T/h.txt" \
  --steps 1000000 --dump-bytes 0x700000:"$N":"$T/b.bin" >/dev/null 2>"$T/e" || true
[ "$(wc -c < "$T/b.bin")" -eq "$N" ] || { cat "$T/e" >&2; echo "hexbin_nan: failed" >&2; exit 1; }
cp "$T/b.bin" "$OUT"

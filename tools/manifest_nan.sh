#!/bin/sh
# manifest_nan.sh FIELDS OUT - emit a 4096-byte manifest from hex fields.
# FIELDS has 10 lines: BID HB HK HG GSZ ROOT TAG KID PK SIG.
set -eu
cd "$(dirname "$0")/.."
[ $# -eq 2 ] || { echo "usage: manifest_nan.sh FIELDS OUT" >&2; exit 2; }
FIELDS=$1; OUT=$2
CLI=${NAN_CLI:-./aarch64/android/nan_cli}
IMG=${MANIFEST_RUN_NAN:-src/nan/manifest_cli_run.nan}
[ -x "$CLI" ] || { echo "manifest_nan: missing $CLI" >&2; exit 1; }
[ -f "$IMG" ] || { echo "manifest_nan: missing $IMG" >&2; exit 1; }
T="${TMPDIR:-$PWD/tmp}/manifest_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
"$CLI" --img "$IMG" --mem 64 --load-bytes 0x400000:"$FIELDS" \
  --steps 5000000 --dump-bytes 0x500000:4096:"$T/m.bin" >/dev/null 2>"$T/e" || true
[ -s "$T/m.bin" ] || { cat "$T/e" >&2; echo "manifest_nan: emit failed" >&2; exit 1; }
[ "$(wc -c < "$T/m.bin")" -eq 4096 ] || { echo "manifest_nan: wrong size" >&2; exit 1; }
cp "$T/m.bin" "$OUT"

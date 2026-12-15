#!/bin/sh
# ots_sign_nan.sh - NaN-native Winternitz-4 manifest signer.
#
#   sh tools/ots_sign_nan.sh ROOTHEX OUTDIR
#
# Same files as tools/ots_sign.sh (sig.hex, pub.hex, kid.hex, anchor.hex),
# but the chains, signature and hex formatting run in src/nan/ots_cli_run.nan.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
[ $# -eq 2 ] || { echo "usage: ots_sign_nan.sh ROOTHEX OUTDIR" >&2; exit 2; }
ROOT=$1
OUT=$2
case "$ROOT" in
  *[!0-9a-fA-F]*) echo "ots_sign_nan: root is not hex" >&2; exit 1 ;;
esac
[ "${#ROOT}" -eq 64 ] || { echo "ots_sign_nan: root must be 32 bytes (64 hex)" >&2; exit 1; }
MASTER=${OTS_MASTER:-build/ots/master.hex}
[ -f "$MASTER" ] || {
  echo "ots_sign_nan: missing $MASTER; run: sh tools/ots_keygen.sh" >&2; exit 1; }
M=$(sed -n '1p' "$MASTER" | tr -d ' \r\n')
case "$M" in
  *[!0-9a-fA-F]*) echo "ots_sign_nan: master is not hex" >&2; exit 1 ;;
esac
[ "${#M}" -eq 64 ] || { echo "ots_sign_nan: master must be 32 bytes" >&2; exit 1; }
[ -f src/nan/ots_cli_run.nan ] || { echo "ots_sign_nan: missing engine" >&2; exit 1; }
[ -x ./aarch64/android/nan_cli ] || { echo "ots_sign_nan: missing nan_cli" >&2; exit 1; }
mkdir -p "$OUT"

TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/ots_sign_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
printf '%s' "$M" > "$T/master.hex"
printf '%s' "$ROOT" > "$T/root.hex"

./aarch64/android/nan_cli --img src/nan/ots_cli_run.nan --mem 64 \
  --load-bytes "0x400000:$T/master.hex" \
  --load-bytes "0x400040:$T/root.hex" \
  --dump-bytes "0xB0000:4288:$OUT/sig.hex" \
  --dump-bytes "0xB2000:64:$OUT/pub.hex" \
  --dump-bytes "0xB2100:32:$OUT/kid.hex" \
  --dump-bytes "0xB4000:1024:$OUT/anchor.hex" \
  --steps 1200000000 --serial > "$T/serial" 2> "$T/err" || true
grep -qx P "$T/serial" || {
  cat -v "$T/serial" >&2
  tail -2 "$T/err" >&2
  echo "ots_sign_nan: engine failed" >&2; exit 1; }
[ "$(wc -c < "$OUT/sig.hex")" -eq 4288 ] || { echo "ots_sign_nan: bad sig" >&2; exit 1; }
[ "$(wc -c < "$OUT/pub.hex")" -eq 64 ] || { echo "ots_sign_nan: bad pub" >&2; exit 1; }
[ "$(wc -c < "$OUT/kid.hex")" -eq 32 ] || { echo "ots_sign_nan: bad kid" >&2; exit 1; }
[ "$(wc -c < "$OUT/anchor.hex")" -eq 1024 ] || { echo "ots_sign_nan: bad anchor" >&2; exit 1; }
printf '\n' >> "$OUT/sig.hex"
printf '\n' >> "$OUT/pub.hex"
printf '\n' >> "$OUT/kid.hex"
printf '\n' >> "$OUT/anchor.hex"

#!/bin/sh
# ots_verify_nan.sh ROOTHEX PUBHEX SIGFILE - NaN-native OTS verifier.
#
# SIGFILE holds the 4288-char signature on one line.  Exit 0 if the
# signature verifies the 32-byte root; nonzero otherwise.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
[ $# -eq 3 ] || { echo "usage: ots_verify_nan.sh ROOTHEX PUBHEX SIGFILE" >&2; exit 2; }
ROOT=$1; PUB=$2; SIGFILE=$3
[ -f "$SIGFILE" ] || { echo "ots_verify_nan: missing $SIGFILE" >&2; exit 2; }
case "$ROOT$PUB" in *[!0-9a-fA-F]*) echo "ots_verify_nan: non-hex root/pub" >&2; exit 1 ;; esac
[ "${#ROOT}" -eq 64 ] || { echo "ots_verify_nan: bad root" >&2; exit 1; }
[ "${#PUB}" -eq 64 ] || { echo "ots_verify_nan: bad pub" >&2; exit 1; }
SIG=$(sed -n '1p' "$SIGFILE" | tr -d ' \r\n')
case "$SIG" in *[!0-9a-fA-F]*) echo "ots_verify_nan: non-hex sig" >&2; exit 1 ;; esac
[ "${#SIG}" -eq 4288 ] || { echo "ots_verify_nan: bad sig length" >&2; exit 1; }
[ -f src/nan/ots_verify_run.nan ] || { echo "ots_verify_nan: missing engine" >&2; exit 1; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/ots_verify_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
printf '%s' "$ROOT" > "$T/root.hex"
printf '%s' "$PUB" > "$T/pub.hex"
printf '%s' "$SIG" > "$T/sig.hex"
./aarch64/android/nan_cli --img src/nan/ots_verify_run.nan --mem 64 \
  --load-bytes "0x400000:$T/root.hex" \
  --load-bytes "0x400040:$T/pub.hex" \
  --load-bytes "0x400080:$T/sig.hex" \
  --steps 1200000000 --serial > "$T/serial" 2> "$T/err" || true
grep -qx P "$T/serial" || {
  grep -qx F "$T/serial" && exit 1
  cat -v "$T/serial" >&2
  tail -2 "$T/err" >&2
  exit 1; }

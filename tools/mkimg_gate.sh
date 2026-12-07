#!/bin/sh
# mkimg_gate.sh - NaN-native mkimg NOTOC path.
# Gold hex + guest .nan -> 66,048-byte boot and 8*LMAX-byte guest image,
# compared byte-for-byte with an embedded host mkimg reference.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/mkimg.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "mkimg: FAIL ($*)" >&2; exit 1; }
IMG=${MKIMG_NAN:-src/nan/mkimg_test.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
timeout 120 ./aarch64/android/nan_cli --img "$IMG" --mem 64 \
  --steps 50000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "NOTOC image mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "mkimg: PASS (NOTOC boot 66048 + guest 32768 bytes; ${steps:-})"

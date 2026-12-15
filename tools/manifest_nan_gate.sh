#!/bin/sh
# manifest_nan_gate.sh - runtime fields -> 4096-byte F16b manifest.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/manifest_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "manifest_nan: FAIL ($*)" >&2; exit 1; }
IMG=${MANIFEST_NAN:-src/nan/manifest_test.nan}
IMG2=${MANIFEST_BYTES_NAN:-src/nan/manifest_bytes_test.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
timeout 60 ./aarch64/android/nan_cli --img "$IMG" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "char manifest mismatch"; }
[ -f "$IMG2" ] || fail "missing $IMG2"
timeout 60 ./aarch64/android/nan_cli --img "$IMG2" --mem 64 \
  --steps 5000000 --serial > "$T/out2" 2> "$T/err2" || true
grep -qx 'P' "$T/out2" || {
  echo '--- serial ---' >&2; cat -v "$T/out2" >&2
  tail -2 "$T/err2" >&2; fail "byte manifest mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "manifest_nan: PASS (runtime fields -> 4096 bytes, char + byte forms; ${steps:-})"

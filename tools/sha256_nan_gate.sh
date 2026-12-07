#!/bin/sh
# sha256_nan_gate.sh - NaN-native SHA-256 vs NIST vectors.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/sha256.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "sha256_nan: FAIL ($*)" >&2; exit 1; }
IMG=${SHA256_NAN:-src/nan/sha256_test.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
timeout 120 ./aarch64/android/nan_cli --img "$IMG" --mem 64 \
  --steps 50000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "digest mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "sha256_nan: PASS (NIST empty/abc/56-byte vectors; ${steps:-})"

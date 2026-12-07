#!/bin/sh
# manifest_cli_nan_gate.sh - --load-bytes hex fields -> 4096-byte manifest.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/manifest_cli.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "manifest_cli_nan: FAIL ($*)" >&2; exit 1; }
IMG=${MANIFEST_CLI_NAN:-src/nan/manifest_cli_test.nan}
FIELDS=${MANIFEST_FIELDS:-src/tests/manifest_fields.txt}
[ -f "$IMG" ] || fail "missing $IMG"
[ -f "$FIELDS" ] || fail "missing $FIELDS"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
timeout 60 ./aarch64/android/nan_cli --img "$IMG" --mem 64 \
  --load-bytes 0x400000:"$FIELDS" --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "manifest mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "manifest_cli_nan: PASS (loaded hex fields -> 4096 bytes; ${steps:-})"

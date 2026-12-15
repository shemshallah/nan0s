#!/bin/sh
# nawk_manifest_selfhost_gate.sh - nasm0 assembles the flattened manifest
# source in-guest and matches every emitted word/class.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nawk_manifest_selfhost.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nawk_manifest_selfhost: FAIL ($*)" >&2; exit 1; }
IMG=${NAWK_MANIFEST_SELFHOST_NAN:-src/nan/nawk_manifest_selfhost.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
timeout 120 ./aarch64/android/nan_cli --img "$IMG" --mem 256 \
  --steps 2000000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "nasm0 manifest self-host did not pass"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "nawk_manifest_selfhost: PASS (nasm0 assembles 132795 words/classes; ${steps:-})"

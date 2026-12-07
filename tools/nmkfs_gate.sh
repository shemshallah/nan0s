#!/bin/sh
# nmkfs_gate.sh - NaN-native NaNFS image builder.
#
# nmkfs_test.nan builds an image from a flat text buffer; nflat_nmkfs.nan
# runs the full nflat -> nmkfs pipeline on the nawk include graph in one
# guest.  Both compare every image byte against an embedded host reference.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nmkfs.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nmkfs: FAIL ($*)" >&2; exit 1; }
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
run() {
  img=$1; label=$2
  [ -f "$img" ] || fail "missing $img"
  timeout 120 ./aarch64/android/nan_cli --img "$img" --mem 64 \
    --steps 50000000 --serial > "$T/out" 2> "$T/err" || true
  grep -qx 'P' "$T/out" || {
    echo '--- serial ---' >&2; cat -v "$T/out" >&2
    tail -2 "$T/err" >&2; fail "$label"; }
  steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
  echo "nmkfs: PASS ($label; ${steps:-})"
}
run src/nan/nmkfs_test.nan "25088-byte image from flat text"
run src/nan/nflat_nmkfs.nan "nflat -> nmkfs pipeline, 25088 bytes"

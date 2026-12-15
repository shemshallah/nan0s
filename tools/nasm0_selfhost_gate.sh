#!/bin/sh
# nasm0_selfhost_gate.sh - nasm0 assembles its own flattened source in-guest.
# The source and the reference words/classes are embedded in the checked-in
# .nan; no gawk, nmk.awk, dd, or cmp is used at gate time.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nasm0_selfhost.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nasm0_selfhost: FAIL ($*)" >&2; exit 1; }
IMG=${NASM0_SELFHOST_NAN:-src/nan/nasm0_selfhost.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
timeout 120 ./aarch64/android/nan_cli --img "$IMG" --mem 64 \
  --steps 200000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "assembler self-host did not pass"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "nasm0_selfhost: PASS (nasm0 assembles 3920 words/classes; ${steps:-})"

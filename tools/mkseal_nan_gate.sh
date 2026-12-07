#!/bin/sh
# mkseal_nan_gate.sh - mkimg cartridge seal primitive fixed vector.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/mkseal.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "mkseal_nan: FAIL ($*)" >&2; exit 1; }
IMG=${MKSEAL_NAN:-src/nan/mkseal_test.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
timeout 60 ./aarch64/android/nan_cli --img "$IMG" --mem 64 --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || { echo '--- serial ---' >&2; cat -v "$T/out" >&2; tail -2 "$T/err" >&2; fail "seal mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "mkseal_nan: PASS (FNV A/B + class chain; ${steps:-})"

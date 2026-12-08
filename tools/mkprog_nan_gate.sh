#!/bin/sh
# mkprog_nan_gate.sh - named program-file store format and API.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/mkprog.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail(){ echo "mkprog: FAIL ($*)" >&2; exit 1; }
IMG=${MKPROG_NAN:-src/nan/mkprog_test.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing nan_cli"
timeout 60 ./aarch64/android/nan_cli --img "$IMG" --mem 16 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "format/find/add mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "mkprog: PASS (named word store: format/find/get/add, names, limits; ${steps:-})"

#!/bin/sh
# mkcart_nan_gate.sh - simplified cartridge store/title/TOC.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/mkcart.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail(){ echo "mkcart_nan: FAIL ($*)" >&2; exit 1; }
IMG=${MKCART_NAN:-src/nan/mkcart_test.nan}
[ -f "$IMG" ] || fail "missing $IMG"
timeout 60 ./aarch64/android/nan_cli --img "$IMG" --mem 64 --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || { cat -v "$T/out" >&2; tail -2 "$T/err" >&2; fail "mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "mkcart_nan: PASS (store + seals + title + TOC; ${steps:-})"

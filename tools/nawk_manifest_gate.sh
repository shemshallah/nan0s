#!/bin/sh
# nawk_manifest_gate.sh - self-checking NaN-Awk manifest gate.
# The expected 4096-byte manifest is embedded in guest memory and compared
# by NaN code; this gate uses no gawk, dd, or cmp.  The nmk.awk assembler is
# still the host bootstrap until the nasm0 path replaces it.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nawk_manifest.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nawk_manifest: FAIL ($*)" >&2; exit 1; }
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"

awk -f tools/nmk.awk -v CMD=emit src/tests/nawk_manifest_test.nas \
  > "$T/t.nan" 2> "$T/emit.e" || { cat "$T/emit.e" >&2; fail emit; }
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 256 \
  --steps 2000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "self-check did not pass"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "nawk_manifest: PASS (self-checked 4096 bytes; ${steps:-})"

#!/bin/sh
# nawk_manifest_gate.sh - byte-compare the NaN-Awk manifest_mk port against
# the host awk reference on a fixed vector.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nawk_manifest.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nawk_manifest: FAIL ($*)" >&2; exit 1; }
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"

HB=$(python3 -c 'print(bytes(range(0,32)).hex())')
HK=$(python3 -c 'print(bytes(range(32,64)).hex())')
HG=$(python3 -c 'print(bytes(range(64,96)).hex())')
KID=$(python3 -c 'print(bytes(range(96,112)).hex())')
PK=$(python3 -c 'print(bytes(range(112,144)).hex())')
ROOT=$(python3 -c 'print(bytes(range(144,176)).hex())')
TAG=$(python3 -c 'print(bytes(range(176,208)).hex())')
SIG=$(python3 -c 'print(bytes(i & 255 for i in range(2144)).hex())')

gawk -f tools/manifest_mk.awk -v HB="$HB" -v HK="$HK" -v HG="$HG" \
  -v GSZ=8192 -v BID=12345678 -v ROOT="$ROOT" -v TAG="$TAG" \
  -v KID="$KID" -v PK="$PK" -v SIG="$SIG" > "$T/ref.bin" \
  || fail "host awk reference"

awk -f tools/nmk.awk -v CMD=emit src/tests/nawk_manifest_test.nas \
  > "$T/t.nan" 2> "$T/emit.e" || { cat "$T/emit.e" >&2; fail emit; }
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 256 \
  --steps 2000000 --serial --dump-bytes 0x200000:4096:"$T/got.bin" \
  > "$T/out" 2> "$T/err" || true
cmp -s "$T/ref.bin" "$T/got.bin" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  ls -l "$T/ref.bin" "$T/got.bin" >&2 2>/dev/null || true
  fail "manifest bytes differ"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "nawk_manifest: PASS (4096 bytes match manifest_mk.awk; ${steps:-})"

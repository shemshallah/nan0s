#!/bin/sh
# nanrun_file_nan_gate.sh - file-loaded .nan text runs under in-guest n16i.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nanrun_file.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail(){ echo "nanrun_file: FAIL ($*)" >&2; exit 1; }
IMG=${NANRUN_RUN_NAN:-src/nan/nanrun_run.nan}
PROG=${NANRUN_PROG:-src/nan/nanfs_test.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -f "$PROG" ] || fail "missing $PROG"
[ -x ./aarch64/android/nan_cli ] || fail "missing nan_cli"
timeout 60 ./aarch64/android/nan_cli --img "$IMG" --mem 16 \
  --load-bytes "0x400000:$PROG" --steps 50000000 --serial \
  > "$T/out" 2> "$T/err" || true
grep -q 'NANFS PASS' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "loaded program mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "nanrun_file: PASS (nanfs_test.nan loaded with --load-bytes -> n16i; ${steps:-})"

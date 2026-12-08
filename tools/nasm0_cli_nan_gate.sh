#!/bin/sh
# nasm0_cli_nan_gate.sh - native assembler front end matches nmk-compatible words.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nasm0_cli.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail(){ echo "nasm0_cli: FAIL ($*)" >&2; exit 1; }
IMG=${NASM0_CLI_NAN:-src/nan/nasm0_cli_run.nan}
SRC=${NASM0_CLI_SRC:-src/tests/nan0s_boot_smoke.nas}
REF=${NASM0_CLI_REF:-src/nan/nasm0_cli_ref.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -f "$SRC" ] || fail "missing $SRC"
[ -f "$REF" ] || fail "missing $REF"
[ -x ./aarch64/android/nan_cli ] || fail "missing nan_cli"
timeout 60 ./aarch64/android/nan_cli --img "$IMG" --mem 128 \
  --load-bytes "0x400000:$SRC" --load-bytes "0x2000000:$REF" \
  --steps 50000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'P' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "assembler mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "nasm0_cli: PASS (native assembler emits/compares nmk-compatible words; ${steps:-})"

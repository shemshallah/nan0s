#!/bin/sh
# nasm0_check.sh - native nmk CMD=check replacement.
#
#   sh tools/nasm0_check.sh FILE.nan 2> check.err
#
# Runs src/nan/nasm0_check_run.nan with FILE loaded at byte 0x400000.  The
# guest rebuilds each canonical word from its near/payload/far fields,
# disassembles it and compares the mnemonic/operands with the comment text.
# Prints nmk-compatible "MISMATCH" / "check: N mismatches" lines to stderr
# and exits nonzero when N != 0.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
[ $# -eq 1 ] || { echo "usage: nasm0_check.sh FILE.nan" >&2; exit 2; }
F=$1
[ -f "$F" ] || { echo "nasm0_check: missing $F" >&2; exit 2; }
[ -x ./aarch64/android/nan_cli ] || { echo "nasm0_check: missing nan_cli" >&2; exit 2; }
[ -f src/nan/nasm0_check_run.nan ] || { echo "nasm0_check: missing checker image" >&2; exit 2; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nasm0_check.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

timeout 300 ./aarch64/android/nan_cli --img src/nan/nasm0_check_run.nan --mem 128 \
  --load-bytes "0x400000:$F" --steps 4000000000 --serial > "$T/out" 2> "$T/err" || true
cat "$T/out" >&2
case $(cat "$T/out") in
  *'check: 0 mismatches'*) exit 0 ;;
  *'check: '*) exit 1 ;;
  *) echo "nasm0_check: no verdict" >&2; tail -3 "$T/err" >&2; exit 2 ;;
esac

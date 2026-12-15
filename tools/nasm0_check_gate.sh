#!/bin/sh
# nasm0_check_gate.sh - native .nan comment checker against known fixtures.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nasm0_check.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nasm0_check: FAIL ($*)" >&2; exit 1; }

[ -x ./aarch64/android/nan_cli ] || fail "missing nan_cli"
sh tools/nasm0_check.sh src/nan/nasm0_cli_ref.nan > /dev/null 2> "$T/ok.err" ||
  { cat "$T/ok.err" >&2; fail "committed reference has mismatches"; }
grep -q 'check: 0 mismatches' "$T/ok.err" || fail "no zero-mismatch verdict"

sh tools/nasm0_check.sh src/tools/nanpack.nan > /dev/null 2> "$T/np.err" ||
  { cat "$T/np.err" >&2; fail "nanpack guest has mismatches"; }
grep -q 'check: 0 mismatches' "$T/np.err" || fail "nanpack verdict missing"

sed 's/MOVI r13,1/MOVI r13,2/' src/nan/nasm0_cli_ref.nan > "$T/bad.nan"
if sh tools/nasm0_check.sh "$T/bad.nan" > /dev/null 2> "$T/bad.err"; then
  cat "$T/bad.err" >&2; fail "corrupted comment was accepted"
fi
grep -q 'MISMATCH' "$T/bad.err" || { cat "$T/bad.err" >&2; fail "no mismatch report"; }

echo "nasm0_check: PASS (native disassembly/comment check, mismatch detection)"

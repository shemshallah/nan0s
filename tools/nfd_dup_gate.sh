#!/bin/sh
# nfd_dup_gate.sh - nfd dup2 + flush + reopen persistence on NPAF.
#
# The guest opens /t.nas for write, duplicates the fd onto fd 1, closes the
# original, writes "hello" through fd 1, closes it (flush), then reopens and
# reads the file.  Serial "5 hello" + P proves the descriptor/refcount path.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nfd_dup.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nfd_dup: FAIL ($*)" >&2; exit 1; }

[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/nfd_dup_test.nas > "$T/t.nan" 2>"$T/emit.err" ||
  { cat "$T/emit.err" >&2; fail "assembly"; }
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 16 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
printf '5 hello\nP\n' > "$T/want"
grep -v '^\[nan_cli\]' "$T/out" > "$T/got" || true
cmp -s "$T/got" "$T/want" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "dup2/flush round trip"
}
echo "nfd_dup: PASS (open/dup2/close/write/close/reopen -> 5 hello)"

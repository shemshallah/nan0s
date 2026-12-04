#!/bin/sh
# nagent_wref_gate.sh - shared weight-root refcounts.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nagent_wref.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "nagent_wref: FAIL ($*)" >&2; exit 1; }
grep -q '^nag_rref_add:' src/lib/nagent.nas || fail "missing rref_add"
grep -q '^nagent_wref:' src/lib/nagent.nas || fail "missing wref"
awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" src/tests/nagent_wref_test.nas \
  > "$T/t.nan" 2> "$T/emit.err" || { cat "$T/emit.err" >&2; fail emit; }
WORDS=$(sed -n 's/^words //p' "$T/emit.err" | tail -1)
[ -n "$WORDS" ] || fail "no words"
[ "$WORDS" -lt 28672 ] || fail "image overlaps stack"
awk -f tools/nmk.awk -v CMD=check "$T/t.nan" 2> "$T/check.err"
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "round-trip"
for sym in nagent_wref nagent_fork nagent_roots; do
  grep -q "^$sym " "$T/labels" || fail "missing $sym"
done
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 --steps 5000000 \
  --serial > "$T/out" 2> "$T/err" || true
[ "$(cat "$T/out")" = "O" ] || { cat -v "$T/out" >&2; fail "no O"; }
printf 'O'

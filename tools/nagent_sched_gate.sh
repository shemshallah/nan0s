#!/bin/sh
# nagent_sched_gate.sh - nagent <-> nansched 2-CPU binding handoff.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nagent_sched.$$"
mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "nagent_sched: FAIL ($*)" >&2; exit 1; }
[ -f src/lib/nagent_sched.nas ] || fail "missing binding lib"
[ -f src/tests/nagent_sched_test.nas ] || fail "missing test image"
grep -q '^nagent_task_bind:' src/lib/nagent_sched.nas || fail "missing bind"
grep -q '^nagent_task_sync:' src/lib/nagent_sched.nas || fail "missing sync"
awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nagent_sched_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
WORDS=$(sed -n 's/^words //p' "$T/emit.err" | tail -1)
[ -n "$WORDS" ] || fail "no word count"
[ "$WORDS" -lt 28672 ] || fail "image $WORDS words reaches the stack"
awk -f tools/nmk.awk -v CMD=check "$T/t.nan" 2> "$T/check.err"
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"
for sym in nagent_task_bind nagent_task_sync nagent_migrate nagent_checkpoint \
           nagent_restore nsched_migrate; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || { cat -v "$T/out" >&2; tail -5 "$T/err" >&2; fail "no O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output not one byte"
printf 'O'

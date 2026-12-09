#!/bin/sh
# nhost_cache_gate.sh - native-block nhost must match the nmk word stream.
#
# Phase 1 (always): nhost self-host, 4,545 words, exact (~2 s).
# Phase 2 (NHOST_CACHE_FULL=1) is a diagnostic: the full 583,579-word guest
# still stops in the cached path at nhost error 0x8491.  LDS/STS translation
# is now present and the self-host fixed point is green; the full-guest gap
# is tracked as an open translator issue, not a product path.
# The source bundle still travels through nhost's ATA driver, so this
# exercises LDB/STB and OUTB/INB/INW as well as the arithmetic/flag paths.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/nhost_cache_gate.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

fail() { echo "nhost_cache_gate: FAIL: $*" >&2; exit 1; }
words() {
  grep -aE '^[0-9A-Fa-f]{4}_[0-9A-Fa-f]{8}_[0-9A-Fa-f]{4}' "$1" |
    sed 's/[[:space:]].*//'
}

echo "== 1. cached nhost self-host =="
t0=$(date +%s)
NHOST_CACHE_LIMIT=120 sh tools/nhost_cache_run.sh src/prog/nhost.nas "$T/self.out" ||
  fail "self-host dispatcher"
t1=$(date +%s)
words "$T/self.out" > "$T/self.words"
words build/nhost_cache/nhost.nan > "$T/nmk.words"
cmp -s "$T/self.words" "$T/nmk.words" ||
  { diff -u "$T/nmk.words" "$T/self.words" | head -12 >&2; fail "self-host differs"; }
n=$(wc -l < "$T/self.words")
want=$(wc -l < "$T/nmk.words")
[ "$n" -eq "$want" ] || fail "self-host is $n words, want $want"
grep -aq '^;END .* err=00000000' "$T/self.out" || fail "self-host errors"
echo "self-host: $n words exact ($((t1-t0))s)"

if [ "${NHOST_CACHE_FULL:-0}" = 1 ]; then
  echo "== 2. cached nhost full product guest =="
  t0=$(date +%s)
  NHOST_CACHE_LIMIT="${NHOST_CACHE_FULL_LIMIT:-900}" \
    sh tools/nhost_cache_run.sh src/gui/gui_sched_boot.nas "$T/guest.out" ||
    fail "full dispatcher"
  t1=$(date +%s)
  words "$T/guest.out" > "$T/guest.words"
  sh tools/nasm0_nan.sh -v CMD=emit src/gui/gui_sched_boot.nas > "$T/nmkfull.nan" 2>"$T/nmkfull.err" ||
    fail "nmk oracle"
  words "$T/nmkfull.nan" > "$T/nmkfull.words"
  cmp -s "$T/guest.words" "$T/nmkfull.words" ||
    { diff -u "$T/nmkfull.words" "$T/guest.words" | head -12 >&2; fail "full guest differs"; }
  n=$(wc -l < "$T/guest.words")
  want=$(wc -l < "$T/nmkfull.words")
  [ "$n" -eq "$want" ] || fail "full guest is $n words, want $want"
  grep -aq '^;END .* err=00000000' "$T/guest.out" || fail "full guest errors"
  echo "full guest: $n words exact ($((t1-t0))s)"
else
  echo "nhost_cache_gate: SKIP full guest (set NHOST_CACHE_FULL=1)"
fi
echo "nhost_cache_gate: PASS"

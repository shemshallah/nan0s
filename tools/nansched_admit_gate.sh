#!/bin/sh
# tools/nansched_admit_gate.sh - reserved-class admission + deadline parking.
#
# Builds src/tests/nansched_admit_test.nas and proves:
#   - three reserved classes (interactive 6, batch 4, speculative 2);
#   - an admitted interactive call and a rejected one;
#   - a rejected speculative call that cannot consume the interactive reserve,
#     then an admitted speculative call after release;
#   - a running admitted call that misses its deadline is parked, releases its
#     reserved ticks, and can be resumed.
#
# On success the gate emits exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NANSCHED_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nansched_admit.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() {
  echo "nansched_admit: FAIL ($*)" >&2
  exit 1
}

[ -f src/lib/nansched_mp.nas ] || fail "missing src/lib/nansched_mp.nas"
[ -f src/tests/nansched_admit_test.nas ] || fail "missing test image"
for sym in NSD_C_ADMIT NSD_T_ADMITCLASS NSD_T_ADMITTICKS NSD_T_ADMITSTATE \
           NSD_PARK nsched_admit_table nsched_admit nsched_admit_release \
           nsched_admit_resume nsched_admit_get; do
  grep -q "^\.equ $sym \|^$sym:" src/lib/nansched_mp.nas || \
    fail "missing $sym"
done
grep -q 'NSD_T_ADMITSTATE' src/lib/nansched_mp.nas || \
  fail "missing admission state"
# The deadline hook must park admitted calls.
grep -q '@nsd_tick_dlrel' src/lib/nansched_mp.nas || \
  fail "missing deadline-miss parking hook"

if ! make -s -C aarch64/android nan_cli 2> "$T/make.err"; then
  if [ -x ./aarch64/android/nan_cli ]; then
    echo "nansched_admit: note: oracle build unavailable; using existing nan_cli" >&2
  else
    cat "$T/make.err" >&2
    fail "cannot build nan_cli"
  fi
fi

awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nansched_admit_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2
    fail "nmk emit"
  }
WORDS=$(sed -n 's/^words //p' "$T/emit.err" | tail -1)
[ -n "$WORDS" ] || fail "no word count"
[ "$WORDS" -lt 28672 ] || fail "image $WORDS words reaches the stack"
awk -f tools/nmk.awk -v CMD=check "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2
  fail "nmk check"
}
grep -q '^check: 0 mismatches$' "$T/check.err" || {
  cat "$T/check.err" >&2
  fail "assembler round-trip"
}
for sym in nsched_admit_table nsched_admit nsched_admit_release \
           nsched_admit_resume nsched_admit_get nsched_tick; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2
  cat -v "$T/out" >&2
  tail -5 "$T/err" >&2
  fail "image did not prove O"
}
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"
printf 'O'

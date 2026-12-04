#!/bin/sh
# tools/nansched_block_gate.sh - block-cache key/epoch + trap-frame seam.
#
# Builds src/tests/nansched_block_test.nas and proves:
#   - task records carry a block key/epoch, trap-frame base and 16:16
#     hit/miss counters;
#   - a one-entry cache misses then hits on the same key/epoch;
#   - an epoch bump forces a miss;
#   - preemption mid-block resumes from the saved frame pc, not the start;
#   - exact per-task counters and argument validation.
#
# On success the gate emits exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NANSCHED_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nansched_block.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() {
  echo "nansched_block: FAIL ($*)" >&2
  exit 1
}

[ -f src/lib/nansched_mp.nas ] || fail "missing src/lib/nansched_mp.nas"
[ -f src/tests/nansched_block_test.nas ] || fail "missing test image"
for sym in NSD_T_BLOCKKEY NSD_T_BLOCKEPOCH NSD_T_FRAME NSD_T_BLOCKCTR \
           nsched_block nsched_frame nsched_block_result nsched_block_get; do
  grep -q "^\.equ $sym \|^$sym:" src/lib/nansched_mp.nas || \
    fail "missing $sym"
done

if ! make -s -C aarch64/android nan_cli 2> "$T/make.err"; then
  if [ -x ./aarch64/android/nan_cli ]; then
    echo "nansched_block: note: oracle build unavailable; using existing nan_cli" >&2
  else
    cat "$T/make.err" >&2
    fail "cannot build nan_cli"
  fi
fi

awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nansched_block_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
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
for sym in nsched_block nsched_frame nsched_block_result nsched_block_get \
           nsched_pop nsched_preempt nsched_push; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 8000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2
  cat -v "$T/out" >&2
  tail -5 "$T/err" >&2
  fail "image did not prove O"
}
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"
printf 'O'

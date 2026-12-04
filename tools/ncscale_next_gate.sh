#!/bin/sh
# ncscale_next_gate.sh - word-skip ncs_next_online gate.
#
# Pure-NaN proof:
#   - next online at/after start, including start on an online core;
#   - sparse zero-word skipping with a probe counter (<=8 for a nearby bit);
#   - far hits stay within 128 bitmap-word probes;
#   - wrap from near the end to a low online core;
#   - empty bitmap and out-of-range start return -1.
#
# On success the gate emits exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/ncscale_next.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() {
  echo "ncscale_next: FAIL ($*)" >&2
  exit 1
}

[ -f src/lib/ncscale.nas ] || fail "missing src/lib/ncscale.nas"
[ -f src/tests/ncscale_next_test.nas ] || fail "missing test image"
for sym in NCS_C_PROBES ncs_next_online; do
  grep -q "^\.equ $sym \|^$sym:" src/lib/ncscale.nas || fail "missing $sym"
done
grep -q '@ncs_mask_tab' src/lib/ncscale.nas || fail "bit mask table unused"
grep -q 'ST r3,r2,13' src/lib/ncscale.nas || fail "probe counter unused"

awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/ncscale_next_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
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
for sym in ncs_next_online ncs_online_set ncs_online_clear ncs_init; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 50000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2
  cat -v "$T/out" >&2
  tail -5 "$T/err" >&2
  fail "image did not prove O"
}
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"
printf 'O'

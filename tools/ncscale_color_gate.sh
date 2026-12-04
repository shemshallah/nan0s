#!/bin/sh
# ncscale_color_gate.sh - 4096-core cache-color placement + histogram.
#
# Pure-NaN proof:
#   - ncs_place_stacks(64,2) mixes each sparse x2APIC id into colors 2..63;
#   - buckets 0/1 (shared text / guard band) stay empty;
#   - the 64-bucket histogram sums to 4096 and no bucket exceeds 112;
#   - an empty available band (colors=2, reserved=2) is rejected.
#
# On success the gate emits exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/ncscale_color.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() {
  echo "ncscale_color: FAIL ($*)" >&2
  exit 1
}

[ -f src/lib/ncscale.nas ] || fail "missing src/lib/ncscale.nas"
[ -f src/tests/ncscale_color_test.nas ] || fail "missing test image"
for sym in NR_COLOR ncs_place_stacks ncs_color ncs_color_hist ncs_set_color; do
  grep -q "^\.equ $sym \|^$sym:" src/lib/ncscale.nas || fail "missing $sym"
done
grep -q 'MODU' src/lib/ncscale.nas || fail "color mix has no modulo"
grep -q 'ST r7,r6,27' src/lib/ncscale.nas || fail "color is not stored in NR_COLOR"

awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/ncscale_color_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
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
for sym in ncs_place_stacks ncs_color ncs_color_hist ncs_init; do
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

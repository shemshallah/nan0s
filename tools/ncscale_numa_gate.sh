#!/bin/sh
# ncscale_numa_gate.sh - sparse-node SRAT/SLIT dispatch preference.
#
# Pure-NaN proof:
#   - ncs_init_numa folds an SRAT node table and an 8x8 SLIT matrix into the
#     NanCore records and context;
#   - ncs_index_node resolves sparse APIC ids to nodes 0/2/5/7;
#   - ncs_pick_ready chooses the nearest ready core by distance (ties ->
#     lowest index), then the next-nearest after clears, then -1;
#   - a node id outside the matrix is rejected at init.
#
# On success the gate emits exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/ncscale_numa.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() {
  echo "ncscale_numa: FAIL ($*)" >&2
  exit 1
}

[ -f src/lib/ncscale.nas ] || fail "missing src/lib/ncscale.nas"
[ -f src/tests/ncscale_numa_test.nas ] || fail "missing test image"
for sym in ncs_init_numa ncs_index_node ncs_pick_ready NCS_C_DIST NCS_C_NODES; do
  grep -q "^\.equ $sym \|^$sym:" src/lib/ncscale.nas || fail "missing $sym"
done
grep -q 'LD r9,r9,0' src/lib/ncscale.nas || \
  fail "pick_ready does not read the distance matrix"

awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/ncscale_numa_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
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
for sym in ncs_init_numa ncs_index_node ncs_pick_ready ncs_ready_set ncs_init; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2
  cat -v "$T/out" >&2
  tail -5 "$T/err" >&2
  fail "image did not prove O"
}
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"
printf 'O'

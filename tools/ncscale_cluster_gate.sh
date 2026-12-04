#!/bin/sh
# ncscale_cluster_gate.sh - MADT type 9 cluster/package + 4096-core histogram.
#
# Pure-NaN proof:
#   - a raw 4096-entry x2APIC MADT (type 9, 16-byte records) is parsed with
#     byte loads;
#   - every x2APIC id maps through ncs_index and gets cluster=id>>8 and
#     package=id>>10 stored in its NanCore record (+25/+26);
#   - all 4096 cores are online;
#   - the cluster histogram is 16 buckets x 256 cores and sums to 4096;
#   - every core's READY bit has exactly one claimant winner and one loser.
#
# On success the gate emits exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/ncscale_cluster.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() {
  echo "ncscale_cluster: FAIL ($*)" >&2
  exit 1
}

[ -f src/lib/ncscale.nas ] || fail "missing src/lib/ncscale.nas"
[ -f src/tests/ncscale_cluster_test.nas ] || fail "missing test image"
for sym in NR_CLUSTER NR_PACKAGE ncs_madt_cluster ncs_cluster_hist \
           ncs_set_cluster ncs_cluster ncs_claim; do
  grep -q "^\.equ $sym \|^$sym:" src/lib/ncscale.nas || fail "missing $sym"
done
grep -q 'LDB r6,r1,0' src/lib/ncscale.nas || \
  fail "MADT parser does not read entry bytes"
grep -q 'LDB r7,r1,1' src/lib/ncscale.nas || \
  fail "MADT parser does not read entry lengths"
grep -q 'CALL @ncs_atom_andnot' src/lib/ncscale.nas || \
  fail "claim does not go through the CAS helper"
grep -q 'CALL @ncs_claim' src/tests/ncscale_cluster_test.nas || \
  fail "test does not exercise ncs_claim"

awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/ncscale_cluster_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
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
for sym in ncs_madt_cluster ncs_cluster_hist ncs_cluster ncs_claim ncs_init; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done
timeout 120 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 100000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2
  cat -v "$T/out" >&2
  tail -5 "$T/err" >&2
  fail "image did not prove O"
}
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"
printf 'O'

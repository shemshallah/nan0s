#!/bin/sh
# tools/nansched_aff_gate.sh - 4096-bit affinity with a 32-CPU fast path.
#
# Builds src/tests/nansched_aff_test.nas and proves:
#   - NC_NODE-derived masks populate the low 32-bit word and the 128-word
#     bitmap, including a CPU moved from node 0 to node 1;
#   - push honors the fast mask and the extended bitmap;
#   - bit 4095 is addressable and queryable;
#   - steal honors the thief's extended affinity, both allow and deny.
#
# On success the gate emits exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NANSCHED_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nansched_aff.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() {
  echo "nansched_aff: FAIL ($*)" >&2
  exit 1
}

[ -f src/lib/nansched_mp.nas ] || fail "missing src/lib/nansched_mp.nas"
[ -f src/tests/nansched_aff_test.nas ] || fail "missing test image"
for sym in NSD_T_AFFPTR NSD_AFF_BITS nsched_affinity_wide \
           nsched_affinity_nc nsched_affinity_get; do
  grep -q "^\.equ $sym \|^$sym:" src/lib/nansched_mp.nas || \
    fail "missing $sym"
done
grep -q '^\.equ NSD_MAX_CPUS   4096' src/lib/nansched_mp.nas || \
  fail "NSD_MAX_CPUS is not 4096"
grep -q '^nsd_aff_ok:' src/lib/nansched_mp.nas || \
  fail "missing nsd_aff_ok"
# Every scheduler affinity decision must go through the common tester.
grep -q 'CALL @nsd_aff_ok' src/lib/nansched_mp.nas || \
  fail "affinity checks bypass nsd_aff_ok"

if ! make -s -C aarch64/android nan_cli 2> "$T/make.err"; then
  if [ -x ./aarch64/android/nan_cli ]; then
    echo "nansched_aff: note: oracle build unavailable; using existing nan_cli" >&2
  else
    cat "$T/make.err" >&2
    fail "cannot build nan_cli"
  fi
fi

awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nansched_aff_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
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
for sym in nsched_affinity_wide nsched_affinity_nc nsched_affinity_get \
           nsched_push nsched_steal nsd_aff_ok; do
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

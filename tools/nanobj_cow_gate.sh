#!/bin/sh
# nanobj_cow_gate.sh - shared references and COW object divergence.
#
# Builds src/tests/nanobj_cow_test.nas with the NaN-native assembler and runs it on the
# aarch64/android nan_cli NaN machine.  The image links the real
# src/lib/nanobj.nas; no C harness is linked.
#
# Proves: refs(parent)=1; nobj_ref returns the same capability and refs=2;
# a write through the shared capability is visible through the parent;
# release drops refs back to 1; nobj_cow returns a distinct object with
# generation 1 that copies class/size/payload; child and parent writes
# diverge in both directions; revoking the child bumps it to generation 2,
# invalidates the old child cap and leaves the parent live; forged caps are
# rejected by ref/refs/cow; the last releases free both table slots.
# Success prints exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nanobj_cow.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nanobj_cow: FAIL ($*)" >&2; exit 1; }

[ -f src/lib/nanobj.nas ] || fail "missing src/lib/nanobj.nas"
[ -f src/tests/nanobj_cow_test.nas ] || fail "missing test image"

for sym in nobj_ref nobj_refs nobj_cow nobj_revoke nobj_release; do
  grep -q "^$sym:" src/lib/nanobj.nas || fail "missing $sym"
done
grep -q "@nobj_ref$" src/tests/nanobj_cow_test.nas || fail "test does not call nobj_ref"
grep -q "@nobj_refs" src/tests/nanobj_cow_test.nas || fail "test does not call nobj_refs"
grep -q "@nobj_cow" src/tests/nanobj_cow_test.nas || fail "test does not call nobj_cow"
grep -q '0x909' src/tests/nanobj_cow_test.nas || fail "no child divergence write"
grep -q '0x707' src/tests/nanobj_cow_test.nas || fail "no parent divergence write"
grep -q '0x202' src/tests/nanobj_cow_test.nas || fail "no shared write proof"
grep -q '0xCA000100' src/tests/nanobj_cow_test.nas || fail "no forged-cap proof"
grep -q 'NOBJ_TAB' src/tests/nanobj_cow_test.nas || fail "no free-slot proof"
grep -q 'NOBJ_G_NEWCAP' src/lib/nanobj.nas || fail "no COW child handle"
grep -q 'NOBJ_G_DSTENT' src/lib/nanobj.nas || fail "no COW destination entry"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nanobj_cow_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
WORDS=$(sed -n 's/^words //p' "$T/emit.err" | tail -1)
[ -n "$WORDS" ] || fail "no word count"
[ "$WORDS" -lt 28672 ] || fail "image $WORDS words reaches the stack"

sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"

for sym in nobj_ref nobj_refs nobj_cow; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "COW self-test did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"

printf 'O\n'
echo "nanobj_cow: PASS (shared refs 1->2->1, COW payload copy, bidirectional divergence, independent generation 1->2, forged caps rejected, slots freed)"

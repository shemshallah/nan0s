#!/bin/sh
# nagent_chain_gate.sh - append-only checkpoint hash chain.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nagent_chain.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "nagent_chain: FAIL ($*)" >&2; exit 1; }
[ -f src/lib/nagent.nas ] || fail "missing nagent.nas"
[ -f src/tests/nagent_chain_test.nas ] || fail "missing test image"
for sym in CK_PREV CK_FRAMEW CK_CAPW CK_TOTAL; do
  grep -q "^\.equ $sym " src/lib/nagent.nas || fail "missing $sym"
done
grep -q '#CK_PREV' src/lib/nagent.nas || fail "prev hash unused"
awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nagent_chain_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
WORDS=$(sed -n 's/^words //p' "$T/emit.err" | tail -1)
[ -n "$WORDS" ] || fail "no word count"
[ "$WORDS" -lt 28672 ] || fail "image $WORDS words reaches the stack"
awk -f tools/nmk.awk -v CMD=check "$T/t.nan" 2> "$T/check.err"
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"
for sym in nagent_checkpoint nagent_restore nagent_ck_seal; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || { cat -v "$T/out" >&2; tail -5 "$T/err" >&2; fail "no O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output not one byte"
printf 'O'

#!/bin/sh
# nmod_smol_forward_gate.sh - one full native token through SmolLM2-135M.
#
# ATA read, GGUF parse, 272-tensor conversion, 30 GQA layers, SwiGLU MLP,
# final norm and tied Q8 logits all run as NaN guest code.  Prints the argmax
# token id as T<8 hex digits>.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "nmod_smol_forward: FAIL (missing $MODEL)" >&2; exit 1; }
size=$(wc -c < "$MODEL" | tr -d ' ')
[ "$size" = 91893088 ] || { echo "nmod_smol_forward: FAIL (fixture size $size)" >&2; exit 1; }
sum=$(sha256sum "$MODEL" | cut -d' ' -f1)
[ "$sum" = bcc3af2849ad6095af57e9b5cd43775256efdc66e306acb529172f92d0c04b03 ] || {
  echo "nmod_smol_forward: FAIL (fixture sha256 $sum)" >&2; exit 1; }

T="$TMPBASE/nmod_smol_forward.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nmod_smol_forward: FAIL ($*)" >&2; exit 1; }

# Sector-granular ATA image: pad the final partial sector.
PAD="$T/model.pad"
cp "$MODEL" "$PAD"
truncate -s 91893248 "$PAD"

# Independent CPU oracle (test path only).  It mirrors the native arithmetic
# order and produces the same first-token id.
CC=${CC:-cc}
$CC -O2 -ffp-contract=off -o "$T/oracle" src/tests/nmod_smol_oracle.c -lm \
  || fail "oracle build"
REF=$("$T/oracle" "$MODEL" 1 30 /dev/null /dev/null | head -1 | awk '{print $1}')
[ "$REF" = "T00000104" ] || fail "oracle token $REF"

awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nmod_smol_forward_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"
awk -f tools/nmk.awk -v CMD=check "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"
for sym in smol_load smol_forward1 nmod_gqa nq_gemv_n nmod_swiglu nmod_argmax; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

t0=$(date +%s)
timeout 900 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 256 \
  --disk "$PAD" --steps 5000000000 --serial > "$T/out" 2> "$T/err" || true
t1=$(date +%s)
got=$(cat "$T/out")
printf '%s\n' "$got"
case "$got" in
  LT[0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F]) ;;
  *) echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
     tail -3 "$T/err" >&2; fail "full forward did not produce a token";;
esac
tok=${got#LT}
[ "T$tok" = "$REF" ] || fail "native $got != oracle $REF"
echo "nmod_smol_forward: PASS (30 layers, token 1 at pos 0 -> $((0x$tok)), oracle agrees)"
sed -n 's/.*steps, rc=.*/&/p' "$T/err" | tail -1
echo "nmod_smol_forward: wall=$((t1-t0))s (load+forward)"

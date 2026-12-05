#!/bin/sh
# nmod_smol_load_gate.sh - native ATA -> GGUF -> converted plan for SmolLM2.
#
# The fixture is the public SmolLM2-135M-Instruct Q4_0 GGUF (91,893,088 bytes)
# supplied through nan_cli --disk.  The guest does the ATA PIO reads, the GGUF
# parse, the 272-record walk and every block conversion in NaN.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "nmod_smol_load: FAIL (missing $MODEL)" >&2; exit 1; }
size=$(wc -c < "$MODEL" | tr -d ' ')
[ "$size" = 91893088 ] || { echo "nmod_smol_load: FAIL (fixture size $size)" >&2; exit 1; }
sum=$(sha256sum "$MODEL" | cut -d' ' -f1)
[ "$sum" = bcc3af2849ad6095af57e9b5cd43775256efdc66e306acb529172f92d0c04b03 ] || {
  echo "nmod_smol_load: FAIL (fixture sha256 $sum)" >&2; exit 1; }

T="$TMPBASE/nmod_smol_load.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "nmod_smol_load: FAIL ($*)" >&2; exit 1; }

# The ATA PIO device is sector-granular.  Pad the GGUF to a 512-byte multiple
# so the final partial sector is read instead of being zero-filled by the
# device backend.  The GGUF bytes themselves are unchanged.
PAD="$T/model.pad"
cp "$MODEL" "$PAD"
truncate -s 91893248 "$PAD"

awk -f tools/nmk.awk -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nmod_smol_load_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/emit.err" || fail "no word count"
awk -f tools/nmk.awk -v CMD=check "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2; fail "nmk check"; }
grep -q '^check: 0 mismatches$' "$T/check.err" || fail "assembler round-trip"
for sym in smol_load smol_convert smol_classify ngguf_parse ata_read28; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done

t0=$(date +%s)
timeout 900 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 256 \
  --disk "$PAD" --steps 3000000000 --serial > "$T/out" 2> "$T/err" || true
t1=$(date +%s)
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2; cat -v "$T/out" >&2
  tail -3 "$T/err" >&2; fail "native load did not prove O"; }
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"
steps=$(sed -n 's/.*steps, rc=.*/&/p' "$T/err" | tail -1)
printf 'O\n'
echo "nmod_smol_load: PASS (ATA 179479 sectors, GGUF 272 records, 30 layers, native conversion)"
[ -n "$steps" ] && echo "$steps"
echo "nmod_smol_load: wall=$((t1-t0))s"

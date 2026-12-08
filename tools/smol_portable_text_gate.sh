#!/bin/sh
# smol_portable_text_gate.sh - full portable ChatML prompt -> text.
#
# This is the slow end-to-end gate: ATA+GGUF load, BPE encode, 30-layer
# incremental prefill, six greedy tokens, detokenize.  It takes about 13
# minutes on the current Android host.  The fast numeric gate is
# tools/smol_scalar_parity_gate.sh.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "smol_portable_text: FAIL (missing $MODEL)" >&2; exit 1; }
[ -x ./aarch64/android/nan_cli ] || {
  echo "smol_portable_text: FAIL (missing aarch64/android/nan_cli)" >&2; exit 1; }
T="$TMPBASE/smol_portable_text.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "smol_portable_text: FAIL ($*)" >&2; exit 1; }

cp "$MODEL" "$T/model.pad"
truncate -s 91893248 "$T/model.pad"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/smol_portable_text_test.nas \
  > "$T/t.nan" 2> "$T/emit.e" || { cat "$T/emit.e" >&2; fail emit; }

t0=$(date +%s)
timeout 1500 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 256 \
  --disk "$T/model.pad" --steps 60000000000 --serial \
  > "$T/out" 2> "$T/err" || true
t1=$(date +%s)
printf 'The capital of France is Paris\n' > "$T/expected"
cmp -s "$T/expected" "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "text mismatch"; }
echo "smol_portable_text: PASS (ChatML -> The capital of France is Paris)"
echo "smol_portable_text: wall=$((t1-t0))s (portable scalar, nan_cli)"

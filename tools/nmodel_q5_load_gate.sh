#!/bin/sh
# nmodel_q5_load_gate.sh - GGUF BF16/Q5 loader -> tiny model token step.
#
# One pure-NaN image parses a minimal GGUF v3 file with BF16 embeddings/norm
# and Q5_0/Q5_1 output projections, converts them through the loader, then
# runs nmod_forward twice (flags 2 and 3) and checks the four logits exactly.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"; T="$TMPDIR/nmod_q5.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

[ -f src/tests/nmodel_q5_load_test.nas ] || { echo "nmodel_q5_load: missing test" >&2; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/nmodel_q5_load_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; exit 1; }
timeout 120 aarch64/android/nan_cli --img "$T/t.nan" --mem 16 --steps 5000000 \
  --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "nmodel_q5_load: FAIL ('$got')" >&2
  tail -3 "$T/err" >&2
  exit 1
}
echo "nmodel_q5_load: PASS (BF16 embed/norm + Q5_0/Q5_1 projections -> nmod logits 1/2/3/4 and 17/18/19/20)"

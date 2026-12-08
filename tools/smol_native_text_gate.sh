#!/bin/sh
# smol_native_text_gate.sh - fast native EXECN ChatML text path.
#
# The GEMV/attention/element kernels run as native AArch64 via nan_cli EXECN.
# nan_cli needs three host mappings:
#   --map-file 0x50000000:arena.bin       native Q4/Q8 arena
#   --map-zero 0x43B00000:0x10000         Q8 acts scratch
#   --load-words 0x02C00000:fallback.bin  F32/Q4_1 fallback (guest words)
#   --load-words 0x01000000:stage_meta.bin GGUF metadata/tokenizer prefix
# The guest plan comes from src/tests/.a64_native_plan.nas.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
MODEL=${NAN0S_SMOL:-$PWD/tmp/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "smol_native_text: FAIL (missing $MODEL)" >&2; exit 1; }
[ -x ./aarch64/android/nan_cli ] || {
  echo "smol_native_text: FAIL (missing aarch64/android/nan_cli)" >&2; exit 1; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/smol_native_text.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "smol_native_text: FAIL ($*)" >&2; exit 1; }

python3 tools/mk_native_arena.py "$MODEL" --all "$T/arena.bin" \
  --manifest "$T/manifest.json" --fallback "$T/fallback.bin" \
  > "$T/pack.json" || fail "pack arena"
python3 tools/mk_smol_plan.py "$T/manifest.json" "$T/plan.nas" \
  > "$T/plan.log" || fail "plan"
sed -i 's/^smol_plan_src:/smol_native_plan_src:/' "$T/plan.nas"
cmp -s "$T/plan.nas" src/tests/.a64_native_plan.nas || fail "stale native plan fixture"
python3 tools/mk_smol_stage.py "$MODEL" "$T/stage_meta.bin" 0x200000 \
  >/dev/null || fail stage

sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_smol_text_test.nas \
  > "$T/text.nan" 2> "$T/emit.e" || { cat "$T/emit.e" >&2; fail emit; }

t0=$(date +%s)
timeout 120 ./aarch64/android/nan_cli --img "$T/text.nan" --mem 256 \
  --map-file 0x50000000:"$T/arena.bin" \
  --map-zero 0x43B00000:0x10000 \
  --load-words 0x02C00000:"$T/fallback.bin" \
  --load-words 0x01000000:"$T/stage_meta.bin" \
  --steps 20000000000 --serial > "$T/out" 2> "$T/err" || true
t1=$(date +%s)
printf 'The capital of France is Paris\n' > "$T/expected"
cmp -s "$T/expected" "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "text mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "smol_native_text: PASS (native EXECN ChatML -> The capital of France is Paris)"
echo "smol_native_text: wall=$((t1-t0))s ${steps:-}"

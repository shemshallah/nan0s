#!/bin/sh
# a64_smol_native_gate.sh - full 30-layer SmolLM2 forward on the A64 core,
# using the native Q4_0/Q8_0 kernels and the Q8 activation path.
#
# The reference token is 28 from the Q8-activation oracle:
#   SMOL_Q8=1 nmod_smol_oracle GGUF 1 30
# (the f32-activation oracle gives 260; the top two logits are separated by
#  only 0.016, so the corner between them is a quantization tie).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_smol_native: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "a64_smol_native: FAIL (missing $MODEL)" >&2; exit 1; }
T="$TMPBASE/a64_smol_native.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_smol_native: FAIL ($*)" >&2; exit 1; }

python3 tools/mk_native_arena.py "$MODEL" --all "$T/arena.bin" \
  --manifest "$T/manifest.json" --fallback "$T/fallback.bin" \
  > "$T/pack.json" || fail "pack arena"
python3 tools/mk_smol_plan.py "$T/manifest.json" "$T/plan.nas" \
  > "$T/plan.log" || fail "plan"
sed -i 's/^smol_plan_src:/smol_native_plan_src:/' "$T/plan.nas"
cmp -s "$T/plan.nas" src/tests/.a64_native_plan.nas || {
  cp "$T/plan.nas" "$T/plan.stale.nas"
  echo "stale src/tests/.a64_native_plan.nas; refreshed copy at $T/plan.stale.nas" >&2
  fail "native plan fixture"; }

( set -a; . tools/a64_smol_env.sh; set +a
  sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_smol_native_fwd_test.nas \
    > "$T/t.nan" 2> "$T/emit.e" ) || { cat "$T/emit.e" >&2; fail emit; }
grep -q '^words ' "$T/emit.e" || fail "no word count"

t0=$(date +%s)
A64_CPU=${A64_CPU:-max} A64_MEM=512M \
  A64_LOAD="$T/arena.bin,0x50000000 $T/fallback.bin,0x5A000000" \
  TMPDIR="$T" timeout 120 sh tools/a64_run.sh "$T/t.nan" 90 \
  > "$T/out" 2> "$T/err" || true
t1=$(date +%s)
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "T0000001C" ] || {
  echo "--- serial ---" >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "token $got"; }
printf 'T0000001C\n'
echo "a64_smol_native: PASS (30 layers, Q4_0/Q8_0 native, token 28 = Q8 oracle)"
echo "a64_smol_native: wall=$((t1-t0))s (QEMU TCG)"

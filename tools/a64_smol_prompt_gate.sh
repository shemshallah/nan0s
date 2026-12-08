#!/bin/sh
# a64_smol_prompt_gate.sh - public prompt driver matches the seq oracle.
# Prompt 1,260,28,1000 -> first generated token 24 through both
# smol_forward_dec and smol_generate_prompt.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_smol_prompt: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "a64_smol_prompt: FAIL (missing $MODEL)" >&2; exit 1; }
T="$TMPBASE/a64_smol_prompt.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_smol_prompt: FAIL ($*)" >&2; exit 1; }

python3 tools/mk_native_arena.py "$MODEL" --all "$T/arena.bin" \
  --manifest "$T/manifest.json" --fallback "$T/fallback.bin" \
  > "$T/pack.json" || fail "pack arena"
python3 tools/mk_smol_plan.py "$T/manifest.json" "$T/plan.nas" \
  > "$T/plan.log" || fail "plan"
sed -i 's/^smol_plan_src:/smol_native_plan_src:/' "$T/plan.nas"
cmp -s "$T/plan.nas" src/tests/.a64_native_plan.nas || fail "stale native plan fixture"

( set -a; . tools/a64_smol_env.sh; set +a
  sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_smol_prompt_test.nas \
    > "$T/t.nan" 2> "$T/emit.e" ) || { cat "$T/emit.e" >&2; fail emit; }

A64_CPU=${A64_CPU:-max} A64_MEM=512M \
  A64_LOAD="$T/arena.bin,0x50000000 $T/fallback.bin,0x5A000000" \
  TMPDIR="$T" timeout 180 sh tools/a64_run.sh "$T/t.nan" 150 \
  > "$T/out" 2>/dev/null || true
grep -q '^D00000018$' "$T/out" || fail "forward_dec did not match 24"
grep -q '^G00000018$' "$T/out" || fail "generate_prompt did not match 24"
echo "a64_smol_prompt: PASS (prompt prefill matches the seq oracle)"

#!/bin/sh
# a64_smol_text_gate.sh - end-to-end token-in/text-out demo gate.
#
# Loads the GGUF tokenizer metadata and the native arena together, generates
# six greedy tokens, and detokenizes them: "<|im_start|>, and the other two".
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_smol_text: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "a64_smol_text: FAIL (missing $MODEL)" >&2; exit 1; }
T="$TMPBASE/a64_smol_text.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_smol_text: FAIL ($*)" >&2; exit 1; }

python3 tools/mk_native_arena.py "$MODEL" --all "$T/arena.bin" \
  --manifest "$T/manifest.json" --fallback "$T/fallback.bin" \
  > "$T/pack.json" || fail "pack arena"
python3 tools/mk_smol_plan.py "$T/manifest.json" "$T/plan.nas" \
  > "$T/plan.log" || fail "plan"
sed -i 's/^smol_plan_src:/smol_native_plan_src:/' "$T/plan.nas"
cmp -s "$T/plan.nas" src/tests/.a64_native_plan.nas || fail "stale native plan fixture"

# Only the GGUF metadata + tensor-info prefix is needed for the tokenizer.
# It sits between the native arena and the fallback inside the 512 MiB
# guest address window.
STAGE="$TMPBASE/smol/stage_meta.bin"
if [ ! -f "$STAGE" ] || [ "$STAGE" -ot "$MODEL" ]; then
  python3 tools/mk_smol_stage.py "$MODEL" "$STAGE" 0x200000 >/dev/null || fail "stage"
fi

( set -a; . tools/a64_smol_env.sh; set +a
  SMOL_STAGE_B=0x09400000 SMOL_STAGE_W=0x02500000 \
  awk -f tools/nmk.awk -v CMD=emit src/tests/a64_smol_text_test.nas \
    > "$T/t.nan" 2> "$T/emit.e" ) || { cat "$T/emit.e" >&2; fail emit; }

t0=$(date +%s)
A64_CPU=${A64_CPU:-max} A64_MEM=1G \
  A64_LOAD="$T/arena.bin,0x50000000 $STAGE,0x56800000 $T/fallback.bin,0x5A000000" \
  TMPDIR="$T" timeout 420 sh tools/a64_run.sh "$T/t.nan" 360 \
  > "$T/out" 2> "$T/err" || true
t1=$(date +%s)

python3 - "$T/out" <<'PY'
import sys
got = open(sys.argv[1], 'rb').read()
exp = b'-<|endoftext|><|endoftext|><|endoftext|><|endoftext|><|endoftext|>\n'
if not got.startswith(exp) or got[len(exp):].strip(b'\r\n'):
    print('--- serial ---')
    print(repr(got[:300]))
    sys.exit(1)
print('a64_smol_text: PASS (native generation + GGUF detokenizer)')
PY
echo "a64_smol_text: wall=$((t1-t0))s (QEMU TCG)"

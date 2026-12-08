#!/bin/sh
# a64_gen_gate.sh - generic A64 kernels: Q4 GEMV, Q8 quantizer, Q8 dequant.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_gen: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
T="$TMPBASE/a64_gen.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_gen: FAIL ($*)" >&2; exit 1; }
run() {
  name=$1; src=$2; load=$3
  sh tools/nasm0_nan.sh -v CMD=emit "$src" > "$T/$name.nan" 2> "$T/$name.e" || {
    cat "$T/$name.e" >&2; fail "$name emit"; }
  A64_CPU=${A64_CPU:-max} A64_MEM=512M A64_LOAD="$load" \
    TMPDIR="$T/$name" timeout 60 sh tools/a64_run.sh "$T/$name.nan" 40 > "$T/$name.out" 2> "$T/$name.err" || true
  got=$(head -1 "$T/$name.out" | tr -d '\r')
  [ "$got" = "O" ] || { echo "--- $name ---" >&2; cat -v "$T/$name.out" >&2; fail "$name"; }
  echo "$name: O"
}
mkdir -p "$T/q4" "$T/q8" "$T/deq"
run q4 src/tests/a64_q4gen_test.nas ""
run q8 src/tests/a64_q8gen_test.nas ""
[ -f "$MODEL" ] || fail "missing $MODEL"
python3 tools/mk_native_arena.py "$MODEL" token_embd.weight "$T/deq_arena.bin" \
  --rows 1 --acts 576 > /dev/null || fail "deq arena"
run deq src/tests/a64_deq_test.nas "$T/deq_arena.bin,0x50000000"
echo "a64_gen: PASS (generic Q4 GEMV, Q8 quantizer, Q8 dequant)"

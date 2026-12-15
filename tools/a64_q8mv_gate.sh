#!/bin/sh
# a64_q8mv_gate.sh - native A64 Q8xQ8 GEMV on token_embd.weight rows.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_q8mv: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "a64_q8mv: FAIL (missing $MODEL)" >&2; exit 1; }
T="$TMPBASE/a64_q8mv.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "a64_q8mv: FAIL ($*)" >&2; exit 1; }
python3 tools/mk_native_arena.py "$MODEL" token_embd.weight "$T/arena.bin" \
  --acts 576 --rows 64 --expect-nas src/tests/.a64_q8mv_data.nas \
  > "$T/manifest.json" || fail "arena pack"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_q8mv_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/e" || fail "no word count"
A64_CPU=${A64_CPU:-max} A64_MEM=512M A64_LOAD="$T/arena.bin,0x50000000" \
  TMPDIR="$T" timeout 90 sh tools/a64_run.sh "$T/t.nan" 60 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "O" ] || {
  echo "--- a64 serial ---" >&2; cat -v "$T/out" >&2
  tail -4 "$T/err" >&2; fail "Q8 GEMV mismatch"; }
printf 'O\n'
echo "a64_q8mv: PASS (token_embd Q8_0, 64x576 rows, 5 chunks)"

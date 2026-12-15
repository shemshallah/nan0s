#!/bin/sh
# a64_real_gate.sh - native A64 GEMV over a real SmolLM2 Q4_0 tensor.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_real: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "a64_real: FAIL (missing $MODEL)" >&2; exit 1; }
T="$TMPBASE/a64_real.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "a64_real: FAIL ($*)" >&2; exit 1; }
python3 tools/mk_native_arena.py "$MODEL" blk.0.attn_q.weight \
  "$T/arena.bin" --acts 576 --expect-nas src/tests/.a64_real_data.nas \
  > "$T/manifest.json" || fail "arena pack"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_real_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/e" || fail "no word count"
A64_CPU=${A64_CPU:-max} A64_MEM=512M A64_LOAD="$T/arena.bin,0x50000000" \
  TMPDIR="$T" timeout 90 sh tools/a64_run.sh "$T/t.nan" 60 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "O" ] || {
  echo "--- a64 serial ---" >&2; cat -v "$T/out" >&2
  tail -4 "$T/err" >&2; fail "real tensor GEMV mismatch"; }
printf 'O\n'
echo "a64_real: PASS (blk.0.attn_q 576x576, all 576 rows exact)"

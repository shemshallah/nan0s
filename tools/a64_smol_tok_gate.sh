#!/bin/sh
# a64_smol_tok_gate.sh - GGUF tokenizer parse + native detokenizer gate.
#
# Expected: token 1,28,284,260,550,827 -> "<|im_start|>, and the other two".
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_smol_tok: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "a64_smol_tok: FAIL (missing $MODEL)" >&2; exit 1; }
T="$TMPBASE/a64_smol_tok.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_smol_tok: FAIL ($*)" >&2; exit 1; }

STAGE="$TMPBASE/smol/stage.bin"
if [ ! -f "$STAGE" ] || [ "$STAGE" -ot "$MODEL" ]; then
  python3 tools/mk_smol_stage.py "$MODEL" "$STAGE" >/dev/null || fail "stage"
fi

( set -a; . tools/a64_smol_env.sh; set +a
  sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_smol_tok_test.nas \
    > "$T/t.nan" 2> "$T/emit.e" ) || { cat "$T/emit.e" >&2; fail emit; }

t0=$(date +%s)
A64_CPU=${A64_CPU:-max} A64_MEM=512M \
  A64_LOAD="$STAGE,0x49000000" \
  TMPDIR="$T" timeout 330 sh tools/a64_run.sh "$T/t.nan" 300 \
  > "$T/out" 2> "$T/err" || true
t1=$(date +%s)

python3 - "$T/out" <<'PY'
import sys
got = open(sys.argv[1], 'rb').read()
exp = b'<|im_start|>, and the other two\n'
if not got.startswith(exp) or got[len(exp):].strip(b'\r\n'):
    print('--- serial ---')
    print(repr(got[:200]))
    sys.exit(1)
print('a64_smol_tok: PASS (GGUF tokenizer parse + detokenizer)')
PY
echo "a64_smol_tok: wall=$((t1-t0))s (QEMU TCG)"

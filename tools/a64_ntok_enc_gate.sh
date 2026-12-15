#!/bin/sh
# a64_ntok_enc_gate.sh - vocab/merge/byte-map/BPE/pre-tokenizer gate.
set -eu
cd "$(dirname "$0")/.."
T="${TMPDIR:-/tmp}/ntokenc.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
STAGE="${NAN0S_TMP:-$PWD/tmp}/smol/stage_meta.bin"
if [ ! -f "$STAGE" ]; then
  MODEL=${NAN0S_SMOL:-$PWD/tmp/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
  python3 tools/mk_smol_stage.py "$MODEL" "$STAGE" 0x200000 >/dev/null
fi
( set -a; . tools/a64_smol_env.sh; set +a
  SMOL_STAGE_B=0x09400000 SMOL_STAGE_W=0x02500000 \
  sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_ntok_vocab_test.nas \
    > "$T/t.nan" 2> "$T/emit.e" ) || { cat "$T/emit.e" >&2; exit 1; }
A64_CPU=max A64_MEM=1G A64_LOAD="$STAGE,0x56800000" \
  TMPDIR="$T" timeout 300 sh tools/a64_run.sh "$T/t.nan" 260 > "$T/out" 2>/dev/null || true
python3 - "$T/out" <<'PY'
import sys
b = open(sys.argv[1], 'rb').read().decode('ascii', 'replace').splitlines()
need = [
 '00000058 00000055 0000005C 0000005F',
 '000300FF 020002FC 09F10AED 38C539C1 79A67AA2',
 '00000001 00006DD8 00000001 00001A25 00000001 00000104 00000001 00004C64 00000001 0000001C',
 '00000001 00000006',
 '00000002 00006DD8 00000389 00000004 00004C64 0000001C 00000389 00000011 00000001 00000389 00000002 0000001C 00000389',
 '00000003 00000053 00000793 00000AC4 00000004 000048D5 000000FA 0000BD08 0000008A',
]
blob = '\n'.join(b)
for n in need:
    if n not in blob:
        print('a64_ntok_enc: FAIL missing:', n)
        print(blob[:500])
        sys.exit(1)
print('a64_ntok_enc: PASS (vocab, merges, byte map, BPE, pre-tokenizer)')
PY

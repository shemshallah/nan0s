#!/bin/sh
# mk_a64_smol_fixture.sh [OUTDIR] - build the A64 SmolLM2 dev fixtures.
#
# Produces, from the public SmolLM2-135M-Instruct Q4_0 GGUF:
#   model.pad             GGUF padded to the ATA sector multiple
#   stage.img             GGUF 4-byte groups in A64 guest-word payloads
#   a64_arena.pck         converted scalar arena, 4-byte payload dump
#   a64_scalar_arena.img  the same arena as 64-bit A64 words (payload << 16)
#   a64_plan.pck          relocated plan payload dump
# and regenerates src/tests/.a64_layer_plan.nas from the plan dump.
#
# The arena is produced by the NaN loader itself (nmod_smol_load_test.nas)
# running on the host nan_cli with the relocated layout from
# tools/a64_smol_env.sh; the two dumps below are guest payload byte ranges.
#
# Native fast-path fixtures are built separately:
#   python3 tools/mk_native_arena.py GGUF --all full_arena.bin \
#     --manifest full_manifest.json --fallback full_fallback.bin
#   python3 tools/mk_smol_plan.py full_manifest.json plan.nas
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
GGUF=${NAN0S_SMOL:-$PWD/tmp/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
OUT=${1:-$PWD/tmp/smol}
[ -f "$GGUF" ] || { echo "missing $GGUF" >&2; exit 1; }
size=$(wc -c < "$GGUF" | tr -d ' ')
[ "$size" = 91893088 ] || { echo "unexpected GGUF size $size" >&2; exit 1; }
mkdir -p "$OUT"
PAD="$OUT/model.pad"
cp "$GGUF" "$PAD"
truncate -s 91893248 "$PAD"
python3 tools/mk_smol_stage.py "$GGUF" "$OUT/stage.img"

T="$OUT/mkfix.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
( set -a; . tools/a64_smol_env.sh; set +a
  sh tools/nasm0_nan.sh -v CMD=emit src/tests/nmod_smol_load_test.nas \
    > "$T/load.nan" 2> "$T/emit.err" ) || { cat "$T/emit.err" >&2; exit 1; }

t0=$(date +%s)
timeout 900 ./aarch64/android/nan_cli --img "$T/load.nan" --mem 256 \
  --disk "$PAD" --steps 3000000000 --serial \
  --dump-bytes 0x08000000:98533376:"$OUT/a64_arena.pck" \
  --dump-bytes 0x0DE00000:1488:"$OUT/a64_plan.pck" \
  > "$T/out" 2> "$T/err" || true
[ "$(cat "$T/out")" = "O" ] || {
  echo "load failed" >&2; tail -2 "$T/err" >&2; exit 1; }

python3 - "$OUT/a64_arena.pck" "$OUT/a64_scalar_arena.img" \
  "$OUT/a64_plan.pck" src/tests/.a64_layer_plan.nas <<'PY'
import struct, sys
a = open(sys.argv[1], 'rb').read()
with open(sys.argv[2], 'wb') as f:
    vals = struct.unpack('<%dI' % (len(a) // 4), a)
    f.write(b''.join(struct.pack('<Q', v << 16) for v in vals))
p = open(sys.argv[3], 'rb').read()
vals = struct.unpack('<%dI' % (len(p) // 4), p)
with open(sys.argv[4], 'w') as f:
    f.write('; relocated plan for A64 layer0 test\nsmol_plan_src:\n')
    for i in range(0, len(vals), 8):
        f.write(' .word ' + ','.join('0x%08X' % v for v in vals[i:i+8]) + '\n')
print('arena words', len(a) // 4, 'plan words', len(vals))
PY
t1=$(date +%s)
echo "a64 smol fixtures: PASS ($OUT, wall=$((t1-t0))s)"

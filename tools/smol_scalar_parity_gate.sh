#!/bin/sh
# smol_scalar_parity_gate.sh - portable scalar forward vs the f32 oracle.
#
# Gates the 2026-12-07 scalar fix:
#   1. single-token top-1 must be 260 (T00000104)
#   2. layer-0 hidden state must be bit-exact vs oracle stage=2
#   3. Q/K/V and attention context must be bit-exact vs oracle stage=4
#   4. incremental prefill/decode prefix top-1 sequence must match the oracle
#
# The scalar path runs on nan_cli with the GGUF as an ATA disk.  The oracle is
# the C reference in src/tests/nmod_smol_seq_oracle.c.  Everything is built in
# a private temp dir under tmp/ and removed on exit.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "smol_scalar_parity: FAIL (missing $MODEL)" >&2; exit 1; }
[ -x ./aarch64/android/nan_cli ] || {
  echo "smol_scalar_parity: FAIL (missing aarch64/android/nan_cli)" >&2; exit 1; }
T="$TMPBASE/smol_scalar_parity.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "smol_scalar_parity: FAIL ($*)" >&2; exit 1; }

# ATA image: the GGUF padded to the 512-byte sector multiple used by smol_load.
cp "$MODEL" "$T/model.pad"
truncate -s 91893248 "$T/model.pad"

cc -O2 -ffp-contract=off -o "$T/oracle" src/tests/nmod_smol_seq_oracle.c -lm \
  || fail "oracle build"

ref=$("$T/oracle" "$MODEL" 1 2>/dev/null | grep -o 'T[0-9A-F]*')
[ "$ref" = "T00000104" ] || fail "oracle top1 $ref"

run() { # run NAME NAN STEPS DUMPBYTES -> guest serial in $T/NAME.out
  name=$1; nan=$2; steps=$3; dump=$4
  timeout 300 ./aarch64/android/nan_cli --img "$nan" --mem 256 \
    --disk "$T/model.pad" --steps "$steps" --serial \
    $dump > "$T/$name.out" 2> "$T/$name.err" || true
}

# 1. single-token scalar forward through all 30 layers.
sh tools/nasm0_nan.sh -v CMD=emit src/tests/smol_scalar_test.nas \
  > "$T/scalar_all.nan" 2> "$T/all.e" || { cat "$T/all.e" >&2; fail emit; }
run all "$T/scalar_all.nan" 20000000000 ""
got=$(head -1 "$T/all.out" | tr -d '\r')
[ "$got" = "T00000104" ] || {
  cat -v "$T/all.out" >&2; fail "scalar top1 $got (expected T00000104)"; }
printf 'smol_scalar_parity: top1 %s = oracle\n' "$got"

# 2. layer-0 hidden state after GQA + MLP vs oracle stage=2.
sh tools/nasm0_nan.sh -v CMD=emit src/tests/smol_scalar_layer0_dump.nas \
  > "$T/scalar_l0.nan" 2> "$T/l0.e" || { cat "$T/l0.e" >&2; fail emit; }
"$T/oracle" "$MODEL" 1 "$T/o_logits.bin" 1 "$T/o_l0.bin" 2 >/dev/null
run l0 "$T/scalar_l0.nan" 3000000000 \
  '--dump-bytes 0x0FC14000:2304:'"$T"'/s_l0.bin'
cmp -s "$T/o_l0.bin" "$T/s_l0.bin" || fail "layer-0 hidden state differs"
printf 'smol_scalar_parity: layer-0 X bit-exact vs oracle stage=2\n'

# 3. q/kt/vt/context vs oracle stage=4, direct QBUF..CTXB dump.
sh tools/nasm0_nan.sh -v CMD=emit src/tests/smol_scalar_gqa_dump.nas \
  > "$T/scalar_gqa.nan" 2> "$T/gqa.e" || { cat "$T/gqa.e" >&2; fail emit; }
"$T/oracle" "$MODEL" 1 "$T/o_logits2.bin" 1 "$T/o_gqa.bin" 4 >/dev/null
run gqa "$T/scalar_gqa.nan" 3000000000 \
  '--dump-bytes 0x0FC1C000:0x10000:'"$T"'/s_gqa.bin'
python3 - "$T/o_gqa.bin" "$T/s_gqa.bin" <<'PY' || exit 1
import struct, sys
o = struct.unpack('<1536f', open(sys.argv[1], 'rb').read())
b = open(sys.argv[2], 'rb').read()
def w(off, n): return struct.unpack_from('<%df' % n, b, off)
s = w(0, 576) + w(0x4000, 192) + w(0x8000, 192) + w(0xC000, 576)
for name, a, z in (('q', 0, 576), ('kt', 576, 768), ('vt', 768, 960),
                   ('ctx', 960, 1536)):
    d = max(abs(s[i] - o[i]) for i in range(a, z))
    if d != 0.0:
        print('smol_scalar_parity: %s max diff %g' % (name, d),
              file=sys.stderr)
        sys.exit(1)
print('smol_scalar_parity: q/kt/vt/context bit-exact vs oracle stage=4')
PY

# 4. incremental prefill/decode: greedy top-1 after each prompt token.
sh tools/nasm0_nan.sh -v CMD=emit src/tests/smol_scalar_prefill_test.nas \
  > "$T/scalar_prefill.nan" 2> "$T/prefill.e" || {
    cat "$T/prefill.e" >&2; fail emit; }
run prefill "$T/scalar_prefill.nan" 20000000000 ""
cat > "$T/prefill.expected" <<'EOF'
P0 T00000104
P1 T0000011A
P2 T00000104
P3 T0000001C
P4 T0000001E
O
EOF
tr -d '\r' < "$T/prefill.out" > "$T/prefill.got"
cmp -s "$T/prefill.expected" "$T/prefill.got" || {
  cat -v "$T/prefill.got" >&2
  fail "prefill prefix top-1 sequence differs"; }
printf 'smol_scalar_parity: incremental prefill prefixes = oracle\n'

echo "smol_scalar_parity: PASS (portable scalar fallback matches f32 oracle)"

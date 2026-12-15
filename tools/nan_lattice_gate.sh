#!/bin/sh
# nan_lattice_gate.sh - the 16-function predicate table, BOOL as the lattice
# step, NaN quieting, and the IEEE-754 unpack check.  No agents, no host tools
# beyond sh and the NaN CLI.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nan_lattice.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "nan_lattice: FAIL ($*)" >&2; exit 1; }

python3 - "$T/sem.nas" <<'PY'
import sys
ops=['FALSE','NOR','NOTAANDB','NOTA','AANDNOTB','NOTB','XOR','NAND','AND','XNOR','B','AIMP','A','BIMP','OR','TRUE']
src=['.org 0','JMP @main','.org 0x1000','main:','  MOVI r13,1','  LA r14,0x80000']
# reachable flag states: 0 above, 1 below, 2 equal
setups=[('  MOVI r1,9','  MOVI r2,5'),('  MOVI r1,5','  MOVI r2,9'),('  MOVI r1,5','  MOVI r2,5')]
for st,(a,b) in enumerate(setups):
    src += [a,b]
    for n,name in enumerate(ops):
        want=(n>>st)&1
        src += ['  MOVI r3,0','  CMP r1,r2',f'  MOVI[{name}] r3,1',
                f'  MOVI r4,{want}','  CMP r3,r4','  JMP[NE] @fail']
src += ['  MOVI r1,0x0F0F','  MOVHI r1,0x0F0F','  MOVI r2,0x00FF','  MOVHI r2,0x00FF',
        '  BOOL.8 r3,r1,r2','  MOVI r4,0x000F','  MOVHI r4,0x000F','  CMP r3,r4','  JMP[NE] @fail',
        '  BOOL.14 r3,r1,r2','  MOVI r4,0x0FFF','  MOVHI r4,0x0FFF','  CMP r3,r4','  JMP[NE] @fail',
        '  BOOL.6 r3,r1,r2','  MOVI r4,0x0FF0','  MOVHI r4,0x0FF0','  CMP r3,r4','  JMP[NE] @fail',
        '  MOVI r1,0x0001','  MOVHI r1,0x7F80','  MOVI r2,0x0000','  MOVHI r2,0x3F80',
        '  FADD r3,r1,r2','  MOVI r4,0x0001','  MOVHI r4,0x7FC0','  CMP r3,r4','  JMP[NE] @fail',
        '  MOVI r1,80','  PUTC r1','  MOVI r1,10','  PUTC r1','  HALT',
        'fail:','  MOVI r1,70','  PUTC r1','  MOVI r1,10','  PUTC r1','  HALT']
open(sys.argv[1],'w').write('\n'.join(src)+'\n')
PY
sh tools/nasm0_nan.sh -v CMD=emit "$T/sem.nas" > "$T/sem.nan" 2> "$T/e" || { cat "$T/e" >&2; fail emit; }
./aarch64/android/nan_cli --img "$T/sem.nan" --mem 64 --steps 2000000 --serial > "$T/out" 2>/dev/null || true
head -1 "$T/out" | grep -qx P || { cat -v "$T/out" | head -3 >&2; fail "predicate/BOOL/NaN semantics"; }

python3 - <<'PY' || exit 1
import struct, math
near=['7FF1','FFF1','7FF8','FFF8']; far=[0xF17F,0xF1FF,0xF87F,0xF8FF]
for n in range(16):
    word=(int(near[n>>2],16)<<48) | (1<<16) | far[n&3]
    d=struct.unpack('<d', struct.pack('<Q', word))[0]
    exp=(word>>52)&0x7FF; sign=(word>>63)&1; quiet=(word>>51)&1
    assert math.isnan(d) and exp==0x7FF, (n, hex(word))
    assert sign==((n>>2)&1), (n,'sign')
    assert quiet==((n>>2)>=2), (n,'quiet')
print('nan_lattice: 16 class words are IEEE-754 NaNs (exp 7FF, sign/quiet = near class)')
PY
# FLIP/LSTEP over all 16 classes and all four index bits (portable C core).
sh tools/nasm0_nan.sh -v CMD=emit src/tests/lattice_ops_test.nas > "$T/ops.nan" 2> "$T/ops.err" || {
  cat "$T/ops.err" >&2; fail emit-flip-lstep; }
./aarch64/android/nan_cli --img "$T/ops.nan" --mem 64 --steps 2000000 --serial > "$T/ops.out" 2>/dev/null || true
head -1 "$T/ops.out" | grep -qx P || { cat -v "$T/ops.out" | head -3 >&2; fail "FLIP/LSTEP matrix"; }
# The shared assembler table and the disassembler must agree on the new ops.
sh tools/nasm0_check.sh "$T/ops.nan" > "$T/check.out" 2>&1 || {
  cat "$T/check.out" >&2; fail "assembler/disassembler"; }
grep -q 'check: 0 mismatches' "$T/check.out" || {
  cat "$T/check.out" >&2; fail "assembler/disassembler mismatch"; }
echo "nan_lattice: PASS (predicates 0..15 over flags 0/1/2, BOOL AND/OR/XOR, FLIP/LSTEP matrix, NaN quieting, IEEE unpack)"

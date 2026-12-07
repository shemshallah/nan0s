; hexbin_run.nas - loaded hex text -> packed binary at 0x700000.
.org 0
JMP @main
.org 0x1000
.include "../lib/hex.nas"
main:
  MOVI r13,1
  LA r14,0x300000
  MOVI r3,0
exp:
  LA r5,0x400000
  ADD r5,r5,r3
  LDB r4,r5,0
  CMP r4,r0
  JMP[EQ] @par
  LA r6,0x60000
  ADD r6,r6,r3
  ST r4,r6,0
  ADD r3,r3,r13
  JMP @exp
par:
  LA r1,0x60000
  ADD r2,r3,r0
  LA r3,0x500000
  CALL @hex_parse
  MOVI r7,0
pack:
  CMP r7,r1
  JMP[GE] @done
  LA r8,0x500000
  ADD r8,r8,r7
  LD r9,r8,0
  LA r10,0x700000
  ADD r10,r10,r7
  STB r9,r10,0
  ADD r7,r7,r13
  JMP @pack
done:
  HALT

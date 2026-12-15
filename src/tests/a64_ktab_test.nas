.org 0
JMP @main
.org 0x10000
.include "../lib/nmod_smol.nas"
main:
  MOVI r13,1
  MOVI r0,0
  MOVI r14,0x7000
  CALL @nobj_init
  CALL @nq_ktab_init
  MOVI r11,0
kt:
  LA r1,#SMOL_KTAB
  ADD r1,r1,r11
  LD r1,r1,0
  CALL @puthex
  MOVI r1,32
  PUTC r1
  ADD r11,r11,r13
  MOVI r2,10
  CMP r11,r2
  JMP[NE] @kt
  MOVI r1,10
  PUTC r1
  HALT
puthex:
  MOVI r2,8
  ADD r3,r1,r0
ph_l:
  SHR r4,r3,28
  MOVI r5,15
  BOOL.8 r4,r4,r5
  MOVI r5,10
  CMP r4,r5
  JMP[LT] @ph_d
  ADDI r4,r4,55
  JMP @ph_p
ph_d:
  ADDI r4,r4,48
ph_p:
  PUTC r4
  SHL r3,r3,4
  SUB r2,r2,r13
  CMP r2,r0
  JMP[NE] @ph_l
  RET

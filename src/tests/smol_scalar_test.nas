; smol_scalar_test.nas - portable scalar path, single-token reference.
.org 0
JMP @main
.org 0x10000
.include "../lib/nmod_smol.nas"
main:
  MOVI r13,1
  MOVI r0,0
  MOVI r14,0x7000
  CALL @nobj_init
  LA r1,#SMOL_SECTORS
  LA r2,#SMOL_STAGE_W
  CALL @smol_load
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@smol_rope_table
  LA r2,#SMOL_ROPETAB
  MOVI r3,16384
rc:
  LD r4,r1,0
  ST r4,r2,0
  ADD r1,r1,r13
  ADD r2,r2,r13
  SUB r3,r3,r13
  JMP[NE] @rc
  MOVI r1,1
  LA r2,#SMOL_LOGITS
  CALL @smol_forward1
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[EQ] @fail
  ST r1,r0,#SMOL_SCR+40
  MOVI r1,84
  PUTC r1
  LD r1,r0,#SMOL_SCR+40
  CALL @puthex
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT
puthex:
  MOVI r2,8
ph_l:
  SHR r4,r1,28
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
  SHL r1,r1,4
  SUB r2,r2,r13
  CMP r2,r0
  JMP[NE] @ph_l
  RET
.org 0x20000
.include ".a64_rope256.nas"

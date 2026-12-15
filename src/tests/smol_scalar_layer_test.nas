; smol_scalar_layer_test.nas - find the first scalar layer that fails.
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
  CALL @smol_embed_row
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,69
  PUTC r1
  MOVI r5,0
  ST r5,r0,#SMOL_SCR+50
lpl:
  LD r5,r0,#SMOL_SCR+50
  MOVI r2,30
  CMP r5,r2
  JMP[GE] @lpd
  ADD r1,r5,r0
  CALL @smol_layer_step
  CMP r1,r0
  JMP[NE] @lbad
  LD r5,r0,#SMOL_SCR+50
  ADD r5,r5,r13
  ST r5,r0,#SMOL_SCR+50
  JMP @lpl
lbad:
  MOVI r1,108
  PUTC r1
  LD r1,r0,#SMOL_SCR+50
  CALL @puthex
  JMP @fail
lpd:
  MOVI r1,76
  PUTC r1
  LA r1,#SMOL_X
  LA r2,#SMOL_PLAN
  LD r2,r2,#SMOL_O_OUTNORM
  MOVI r3,576
  LA r4,#SMOL_EPS
  LA r5,#SMOL_XNORM
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,78
  PUTC r1
  LA r1,#SMOL_PLAN
  LD r1,r1,#SMOL_O_EMBD
  MOVI r2,49152
  MOVI r3,18
  LA r4,#SMOL_XNORM
  LA r5,#SMOL_LOGITS
  MOVI r6,9
  LA r7,@nq8_dot32
  CALL @nq_gemv_n
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,81
  PUTC r1
  LA r1,#SMOL_LOGITS
  MOVI r2,49152
  CALL @nmod_argmax
  CMP r1,r0
  JMP[LT] @fail
  MOVI r1,65
  PUTC r1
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

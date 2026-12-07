; a64_smol_seq_test.nas - native 4-token prefill with RoPE and causal GQA.
; Tokens 1,260,28,1000; reference from nmod_smol_seq_oracle.c is token 24.
.org 0
JMP @main
.org 0x10000
.include "../lib/nmod_smol.nas"
main:
  MOVI r13,1
  MOVI r0,0
  MOVI r14,0x7000
  CALL @nobj_init
  ; native plan
  MOVI r0,0
  MOVI r13,1
  LA r1,@smol_native_plan_src
  LA r2,#SMOL_PLAN
  MOVI r3,372
pc:
  LD r4,r1,0
  ST r4,r2,0
  ADD r1,r1,r13
  ADD r2,r2,r13
  SUB r3,r3,r13
  JMP[NE] @pc
  ; KTAB
  CALL @nq_ktab_init
  ; copy RoPE table to SMOL_ROPETAB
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
  ; forward
  MOVI r0,0
  MOVI r13,1
  LA r1,@tokens
  MOVI r2,4
  LA r3,#SMOL_LOGITS
  CALL @smol_forward_n
  CMP r1,r0
  JMP[LT] @fail
  ST r1,r0,0x6F60
  MOVI r1,84
  PUTC r1
  LD r1,r0,0x6F60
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
.org 0x1A000
.include ".a64_native_plan.nas"
.org 0x1B000
tokens:
 .word 1,260,28,1000
.include ".a64_rope256.nas"

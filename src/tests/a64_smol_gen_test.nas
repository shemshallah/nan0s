; a64_smol_gen_test.nas - greedy incremental generation from seed token 1.
; Tokens 1,260,28,1000; reference from nmod_smol_seq_oracle.c is token 24.
.org 0
JMP @main
.org 0x10000
.include "../lib/nmod_smol.nas"
.include "../translate/a64_mv.nas"
.include "../translate/a64_q8.nas"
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
  LA r6,#SMOL_KTAB
  MOVI r2,16
  SHL r2,r2,16
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_q4mv_gen
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,0
  ST r1,r6,1
  ADDI r2,r2,1024
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_q8mv_gen
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,2
  ST r1,r6,3
  ADDI r2,r2,1024
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_q8quant_gen
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,4
  ST r1,r6,5
  ADDI r2,r2,1024
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_q8deq
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,6
  ST r1,r6,7
  ; copy RoPE table to SMOL_ROPETAB
  LA r1,@smol_rope_table
  LA r2,#SMOL_ROPETAB
  MOVI r3,512
rc:
  LD r4,r1,0
  ST r4,r2,0
  ADD r1,r1,r13
  ADD r2,r2,r13
  SUB r3,r3,r13
  JMP[NE] @rc
  ; generate six tokens from seed 1
  MOVI r0,0
  MOVI r13,1
  MOVI r1,1
  MOVI r2,6
  LA r3,@genout
  CALL @smol_generate
  CMP r1,r0
  JMP[LT] @fail
  MOVI r1,71
  PUTC r1
  MOVI r11,0
pgt:
  LA r2,@genout
  ADD r2,r2,r11
  LD r1,r2,0
  CALL @puthex
  MOVI r1,32
  PUTC r1
  ADD r11,r11,r13
  MOVI r2,6
  CMP r11,r2
  JMP[NE] @pgt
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
.org 0x18000
.include ".a64_native_plan.nas"
.org 0x19000
tokens:
 .word 1,260,28,1000
.org 0x1C000
genout:
 .word 0,0,0,0,0,0
.include ".a64_rope8.nas"

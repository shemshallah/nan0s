; a64_smol_seq_l0_test.nas - 4-token layer-0 state (GQA then MLP).
; Tokens 1,260,28,1000; reference: nmod_smol_seq_oracle stage 1/2.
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
  ; reverse-order embedding: t=3,2,1,0 so SMOL_X (X+0) is not clobbered
  MOVI r0,0
  ST r0,r0,#SMOL_SCR+70
emb:
  LD r1,r0,#SMOL_SCR+70
  MOVI r2,4
  CMP r1,r2
  JMP[GE] @emb_d
  MOVI r2,3
  SUB r2,r2,r1
  ST r2,r0,#SMOL_SCR+71
  LA r3,@tokens
  ADD r3,r3,r2
  LD r1,r3,0
  CALL @smol_embed_row
  CMP r1,r0
  JMP[NE] @fail
  LA r1,#SMOL_X
  LD r2,r0,#SMOL_SCR+71
  MOVI r3,576
  MUL r2,r2,r3
  LA r3,#SMOL_X
  ADD r2,r3,r2
  MOVI r3,576
  CALL @smol_copy_words
  LD r1,r0,#SMOL_SCR+70
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+70
  JMP @emb
emb_d:
  MOVI r0,0
  MOVI r13,1
  MOVI r1,0
  MOVI r2,4
  MOVI r3,0
  LA r4,#SMOL_X
  LA r5,#SMOL_ROPETAB
  CALL @smol_gqa_step_n
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,71
  PUTC r1
  CALL @dump4
  MOVI r0,0
  MOVI r13,1
  MOVI r1,0
  LA r2,#SMOL_X
  MOVI r3,4
  CALL @smol_mlp_step_n
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,77
  PUTC r1
  CALL @dump4
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT
dump4:
  ST r15,r14,0
  ADD r14,r14,r13
  MOVI r0,0
  ST r0,r0,#SMOL_SCR+70
d4t:
  LD r1,r0,#SMOL_SCR+70
  MOVI r2,4
  CMP r1,r2
  JMP[GE] @d4d
  ADDI r2,r1,48
  PUTC r2
  ST r0,r0,#SMOL_SCR+71
d4i:
  LD r1,r0,#SMOL_SCR+71
  MOVI r2,4
  CMP r1,r2
  JMP[GE] @d4n
  LD r2,r0,#SMOL_SCR+70
  MOVI r3,576
  MUL r2,r2,r3
  ADD r2,r2,r1
  LA r3,#SMOL_X
  ADD r2,r3,r2
  LD r1,r2,0
  CALL @puthex
  MOVI r2,32
  PUTC r2
  LD r1,r0,#SMOL_SCR+71
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+71
  JMP @d4i
d4n:
  MOVI r2,10
  PUTC r2
  LD r1,r0,#SMOL_SCR+70
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+70
  JMP @d4t
d4d:
  SUB r14,r14,r13
  LD r15,r14,0
  RET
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
.include ".a64_rope8.nas"

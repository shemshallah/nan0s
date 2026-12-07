; smol_scalar_prefill_test.nas - incremental prefill/decode prefix gate.
;
; Tokenizes 504,3575,282,4649,2056 ("The capital of France is") and prints
; the greedy top-1 after each prefill token.  The f32 oracle reference is
; 260, 282, 260, 28, 30 (hex 104, 11A, 104, 1C, 1E).  This exercises the
; KV-cache path (smol_gqa_dec + nmod_attn_1 + smol_mlp_step), not just the
; single-token smol_layer_step path.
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
  MOVI r5,0
  ST r5,r0,#SMOL_SCR+40
pl:
  LD r5,r0,#SMOL_SCR+40
  MOVI r2,5
  CMP r5,r2
  JMP[GE] @done
  LA r6,@toks
  ADD r6,r6,r5
  LD r1,r6,0
  ADD r2,r5,r0
  CALL @smol_prefill_token
  CMP r1,r0
  JMP[NE] @fail
  LA r1,#SMOL_LOGITS
  CALL @smol_head
  CMP r1,r0
  JMP[LT] @fail
  MOVI r2,80
  PUTC r2
  LD r2,r0,#SMOL_SCR+40
  ADDI r2,r2,48
  PUTC r2
  MOVI r2,32
  PUTC r2
  MOVI r2,84
  PUTC r2
  CALL @puthex
  MOVI r2,10
  PUTC r2
  LD r5,r0,#SMOL_SCR+40
  ADD r5,r5,r13
  ST r5,r0,#SMOL_SCR+40
  JMP @pl
done:
  MOVI r1,79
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
toks:
 .word 504,3575,282,4649,2056
.include ".a64_rope256.nas"

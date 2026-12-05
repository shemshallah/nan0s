; nmod_attn_test.nas - multi-token causal attention over f32 Q/K/V.
;
; Q=K=0 (uniform scores), V rows all 1/2/3/4.  Causal outputs per token are
; 1.0, 1.5, 2.0, 2.5; non-causal all tokens are 2.5.  Prints O on success.

.org 0
JMP @main

.org 0x9000
q:
  .word 0,0,0,0
  .word 0,0,0,0
  .word 0,0,0,0
  .word 0,0,0,0
k:
  .word 0,0,0,0
  .word 0,0,0,0
  .word 0,0,0,0
  .word 0,0,0,0
v:
  .word 0x3F800000,0x3F800000,0x3F800000,0x3F800000
  .word 0x40000000,0x40000000,0x40000000,0x40000000
  .word 0x40400000,0x40400000,0x40400000,0x40400000
  .word 0x40800000,0x40800000,0x40800000,0x40800000
out:
  .word 0,0,0,0
  .word 0,0,0,0
  .word 0,0,0,0
  .word 0,0,0,0

.org 0x10000
.include "../lib/nmod_attn.nas"

main:
  MOVI r0,0
  MOVI r13,1
  MOVI r14,0x7000

  ; causal
  LA r1,@q
  LA r2,@k
  LA r3,@v
  MOVI r4,4
  MOVI r5,4
  LA r6,@out
  MOVI r7,1
  CALL @nmod_attn
  CMP r1,r0
  JMP[NE] @fail
  LA r6,@out
  LD r1,r6,0
  LA r2,0x3F800000
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,4
  LA r2,0x3FC00000
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,8
  LA r2,0x40000000
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,12
  LA r2,0x40200000
  CMP r1,r2
  JMP[NE] @fail

  ; non-causal: every token sees all rows
  LA r1,@q
  LA r2,@k
  LA r3,@v
  MOVI r4,4
  MOVI r5,4
  LA r6,@out
  MOVI r7,0
  CALL @nmod_attn
  CMP r1,r0
  JMP[NE] @fail
  LA r6,@out
  LD r1,r6,0
  LA r2,0x40200000
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,12
  LA r2,0x40200000
  CMP r1,r2
  JMP[NE] @fail

  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

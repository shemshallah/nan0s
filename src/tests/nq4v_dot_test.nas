; nq4v_dot_test.nas - pure-NaN Q4xQ8 VDP4B4 dot correctness.
; 128 weights = 1, 128 activations = 127 (Q8), scale = 1/127 per block.
; Expected 16 lanes * (8*127) * (1/127) = 128.0.
.org 0
JMP @main
.org 0x9000
wpack:
  .word 0x11111111,0x11111111,0x11111111,0x11111111
  .word 0x11111111,0x11111111,0x11111111,0x11111111
  .word 0x11111111,0x11111111,0x11111111,0x11111111
  .word 0x11111111,0x11111111,0x11111111,0x11111111
apack:
  .word 0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F
  .word 0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F
  .word 0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F
  .word 0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F
  .word 0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F
  .word 0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F
  .word 0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F
  .word 0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F,0x7F7F7F7F
scales:
  .word 0x3C010204,0x3C010204,0x3C010204,0x3C010204
out:
  .word 0
.org 0x10000
.include "../lib/nq4v.nas"
main:
  MOVI r13,1
  MOVI r14,0x7000
  LA r1,@wpack
  SHL r1,r1,2
  LA r2,@apack
  SHL r2,r2,2
  LA r3,@scales
  LA r4,@out
  CALL @nq4v_dot128
  CMP r1,r0
  JMP[NE] @fail
  ; out is after wpack(16)+apack(32)+scales(4)=52 words
  LA r2,@out
  LD r1,r2,0
  LA r3,0x43000000
  CMP r1,r3
  JMP[NE] @fail
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

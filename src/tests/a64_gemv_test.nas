; a64_gemv_test.nas - NaN-emitted native NEON Q4xQ8 dot on the A64 core.
; Packed blob at 0x43D90000: 128 weights (1), 128 acts (127), scale 1/127.
; EXECN runs the emitted block; it writes 128.0 bits into guest r1.
.org 0
JMP @main
.org 0x1000
cbuf:
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.org 0x2000
.include "../translate/a64_gemv.nas"
main:
  MOVI r13,1
  MOVI r14,0x7000
  LA r2,@cbuf
  SHL r2,r2,2
  CALL @a64_emit_q4dot128
  MOVI r1,220
  CODELEN r1
  LA r2,@cbuf
  SHL r2,r2,2
  EXECN r2
  LA r5,0x43000000
  CMP r1,r5
  JMP[NE] @fail
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

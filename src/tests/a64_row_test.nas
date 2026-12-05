; a64_row_test.nas - native NEON 576-wide row GEMV emitted by NaN.
; 576 weights (1) x 576 acts (127), scale 1/127 -> 576.0.
.org 0
JMP @main
.org 0x1000
cbuf:
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.org 0x2000
.include "../translate/a64_row.nas"
main:
  MOVI r13,1
  MOVI r14,0x7000
  LA r2,@cbuf
  SHL r2,r2,2
  CALL @a64_emit_q4row576
  CODELEN r1
  LA r2,@cbuf
  SHL r2,r2,2
  EXECN r2
  LA r5,0x44100000
  CMP r1,r5
  JMP[NE] @fail
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

; a64_jit_test.nas - NaN encoder -> native A64 block -> CODELEN/EXECN.
; Emits: movz x0,#42; str w0,[x21,#4]; ret
; The block writes 42 into guest r1.  Prints O on success.
.org 0
JMP @main
.org 0x1000
cbuf:
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.org 0x2000
.include "../translate/common.nas"
.include "../translate/a64.nas"
main:
  MOVI r13,1
  MOVI r14,0x7000
  LA r2,@cbuf
  SHL r2,r2,2
  MOVI r1,42
  MOVI r3,0
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  MOVI r3,0
  MOVI r4,4
  CALL @a64_emit_str_w21
  ADDI r2,r2,4
  CALL @a64_emit_ret
  ADDI r2,r2,4

  MOVI r1,12
  CODELEN r1
  LA r2,@cbuf
  SHL r2,r2,2
  EXECN r2
  MOVI r5,42
  CMP r1,r5
  JMP[NE] @fail
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

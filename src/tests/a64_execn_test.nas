; a64_execn_test.nas - A64 CODELEN/EXECN runs native code emitted as data.
; The native block writes 42 into guest r1.
.org 0
JMP @main
.org 0x1000
code:
  .word 0x52800540,0xB90006A0,0xD65F03C0
.org 0x2000
main:
  MOVI r13,1
  MOVI r14,0x7000
  MOVI r1,12
  CODELEN r1
  LA r2,0x4000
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

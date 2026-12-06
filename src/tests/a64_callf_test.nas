; a64_callf_test.nas - CALLF to a target above 64 KiB and RET back.
.org 0
JMP @main
.org 0x100
main:
  MOVI r13,1
  MOVI r0,0
  CALLF @farfn
  MOVI r2,79
  PUTC r2
  HALT
.org 0x10000
farfn:
  MOVI r2,65
  PUTC r2
  RET

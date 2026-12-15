; a64_vec_test.nas - AArch64 core vector family smoke test.
; VLOAD/VDP4B4 lane 0 must be 1016; VSET/VGET and VBCAST/VADD32 checks.
; Prints O on success, F on failure.
.org 0
JMP @main
.org 0x1000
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
.org 0x2000
.include "../lib/nq4v.nas"
main:
  MOVI r13,1
  MOVI r14,0x7000
  LA r1,@wpack
  SHL r1,r1,2
  VLOAD r1,r1
  LA r1,@apack
  SHL r1,r1,2
  VLOAD r2,r1
  ADDI r1,r1,64
  VLOAD r3,r1
  VDP4B4 r4,r1,r2
  VGET r5,r4,0
  LA r6,1016
  CMP r5,r6
  JMP[NE] @fail

  VZERO r0
  LA r5,0x12345678
  VSET r0,r5,3
  VGET r6,r0,3
  CMP r6,r5
  JMP[NE] @fail

  LA r5,1
  VBCAST r1,r5
  LA r5,2
  VBCAST r2,r5
  VADD32 r3,r1,r2
  VGET r4,r3,0
  LA r5,3
  CMP r4,r5
  JMP[NE] @fail

  LA r1,@wpack
  SHL r1,r1,2
  LA r2,@apack
  SHL r2,r2,2
  LA r3,@scales
  LA r4,@out
  CALL @nq4v_dot128
  CMP r1,r0
  JMP[NE] @fail
  LA r4,@out
  LD r5,r4,0
  LA r6,0x43000000
  CMP r5,r6
  JMP[NE] @fail

  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

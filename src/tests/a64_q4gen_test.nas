; a64_q4gen_test.nas - generic Q4 GEMV reads wbase/rows/chunks/out from guest regs.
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
.include "../translate/a64_mv.nas"
main:
  MOVI r13,1
  MOVI r14,0x7000
  ; copy the fixture acts chunks to the native scratch 0x43B00000
  LA r2,@cbuf
  SHL r2,r2,2
  LA r1,0xB94006A1
  CALL @common_emit32
  ADDI r2,r2,4
  LA r1,0xB9400EA3
  CALL @common_emit32
  ADDI r2,r2,4
  LA r1,0xB94012A4
  CALL @common_emit32
  ADDI r2,r2,4
  LA r1,0xB8404420
  CALL @common_emit32
  ADDI r2,r2,4
  LA r1,0xB8004460
  CALL @common_emit32
  ADDI r2,r2,4
  LA r1,0xF1001084
  CALL @common_emit32
  ADDI r2,r2,4
  LA r1,0x54FFFFA1
  CALL @common_emit32
  ADDI r2,r2,4
  LA r1,0xD65F03C0
  CALL @common_emit32
  ADDI r2,r2,4
  MOVI r1,32
  CODELEN r1
  MOVI r1,0x43D9
  SHL r1,r1,16
  MOVI r5,320
  ADD r1,r1,r5
  MOVI r3,0x43B0
  SHL r3,r3,16
  MOVI r4,288
  LA r2,@cbuf
  SHL r2,r2,2
  EXECN r2
  ; generic Q4 kernel
  LA r2,@cbuf
  SHL r2,r2,2
  CALL @a64_emit_q4mv_gen
  CODELEN r1
  MOVI r1,0x43D9
  SHL r1,r1,16
  MOVI r3,2
  MOVI r4,2
  MOVI r5,0x9000
  LA r2,@cbuf
  SHL r2,r2,2
  EXECN r2
  MOVI r1,0x9000
  LD r1,r1,0
  LA r2,0xC31C0000
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,0x9001
  LD r1,r1,0
  LA r2,0x45120000
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

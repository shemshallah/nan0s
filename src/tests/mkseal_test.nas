; mkseal_test.nas - generated. Cartridge seal fixed vector.
.org 0
JMP @main
.org 0x1000
.include "../lib/mkseal.nas"
main:
  MOVI r13,1
  LA r14,0x300000
  LA r1,@cls
  LA r2,@pay
  MOVI r3,4
  CALL @mk_seal
  ST r1,r0,0x6000
  ST r2,r0,0x6001
  ST r3,r0,0x6002
  LD r1,r0,0x6000
  LA r2,3890759577
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r0,0x6001
  LA r2,2707742391
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r0,0x6002
  LA r2,4656
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,80
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
cls:
 .word 1,2,3,0
pay:
 .word 287454020,3735928559,0,4294967295

; nanrun_test.nas - parse .nan text into raw words, then run it under n16i.
.org 0
JMP @main
.org 0x1000
.include "../lib/nanrun.nas"
.include "../tools/n16i.nas"

main:
  MOVI r13,1
  LA r14,0x300000

  LA r1,@hello_nan
  SHL r1,r1,2
  MOVI r2,152
  LA r3,0x700000
  MOVI r4,16
  CALL @nanrun_load
  CMP r2,r0
  JMP[NE] @fail
  MOVI r3,8
  CMP r1,r3
  JMP[NE] @fail

  ; word 0 has class 15 (near FFF8, far F8FF) and MOVI r1,72
  LA r5,0x1C0000
  LDN r6,r5,0
  MOVI r7,15
  CMP r6,r7
  JMP[NE] @fail
  LD r6,r5,0
  LA r7,0x01100048
  CMP r6,r7
  JMP[NE] @fail
  ADDI r5,r5,1
  LDN r6,r5,0
  MOVI r7,15
  CMP r6,r7
  JMP[NE] @fail
  LD r6,r5,0
  LA r7,0x15100000
  CMP r6,r7
  JMP[NE] @fail

  ; execute: HI\n
  MOVI r1,0
  LA r2,0x1C0000
  MOVI r3,0xFFFF
  CALL @n16i_run
  HALT

fail:
  MOVI r1,70
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

hello_nan:
 .str "FFF8_01100048_F8FF\nFFF8_15100000_F8FF\nFFF8_01100049_F8FF\nFFF8_15100000_F8FF\nFFF8_0110000A_F8FF\nFFF8_15100000_F8FF\nFFF8_FF000000_F8FF\n7FF8_FFFFFFFF_F87F\n"

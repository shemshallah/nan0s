; a64_q8_test.nas - native Q8 quantizer over 18 blocks (576 acts).
; 18 blocks x 32 values; every block max is 127 so d=1 and q=x.  The test
; dumps each 128-byte act segment and each 4-scale segment separately.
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
.include "../translate/a64_q8.nas"
main:
  MOVI r13,1
  MOVI r14,0x7000
  LA r1,@g_src
  LA r2,@cbuf
  SHL r2,r2,2
  MOVI r3,0x43B0
  SHL r3,r3,16
  MOVI r4,18
  CALL @a64_emit_q8quant
  CODELEN r1
  LA r2,@cbuf
  SHL r2,r2,2
  EXECN r2

  MOVI r11,0
actl:
  MOVI r1,0x43B0
  SHL r1,r1,16
  MOVI r5,144
  MUL r5,r11,r5
  ADD r1,r1,r5
  MOVI r3,0x9000
  MOVI r5,32
  MUL r5,r11,r5
  ADD r3,r3,r5
  MOVI r4,32
  CALL @a64_emit_dump
  CODELEN r1
  LA r2,@cbuf
  SHL r2,r2,2
  EXECN r2
  ADD r11,r11,r13
  MOVI r1,5
  CMP r11,r1
  JMP[NE] @actl

  MOVI r12,0
scal:
  MOVI r1,0x43B0
  SHL r1,r1,16
  MOVI r5,144
  MUL r5,r12,r5
  ADD r1,r1,r5
  MOVI r5,128
  ADD r1,r1,r5
  MOVI r3,0xA000
  MOVI r5,4
  MUL r5,r12,r5
  ADD r3,r3,r5
  MOVI r4,4
  CALL @a64_emit_dump
  CODELEN r1
  LA r2,@cbuf
  SHL r2,r2,2
  EXECN r2
  ADD r12,r12,r13
  MOVI r1,5
  CMP r12,r1
  JMP[NE] @scal

  MOVI r6,0
cmpa:
  MOVI r1,0x9000
  ADD r1,r1,r6
  LD r1,r1,0
  LA r2,@g_ea
  ADD r2,r2,r6
  LD r2,r2,0
  CMP r1,r2
  JMP[NE] @fail
  ADD r6,r6,r13
  MOVI r1,160
  CMP r6,r1
  JMP[NE] @cmpa
  MOVI r6,0
cmps:
  MOVI r1,0xA000
  ADD r1,r1,r6
  LD r1,r1,0
  LA r2,@g_es
  ADD r2,r2,r6
  LD r2,r2,0
  CMP r1,r2
  JMP[NE] @fail
  ADD r6,r6,r13
  MOVI r1,20
  CMP r6,r1
  JMP[NE] @cmps
  MOVI r1,79
  PUTC r1
  HALT
fail:
  ST r6,r0,0x6F20
  MOVI r1,70
  PUTC r1
  MOVI r1,32
  PUTC r1
  LD r1,r0,0x6F20
  CALL @puthex
  MOVI r1,10
  PUTC r1
  HALT
puthex:
  MOVI r2,8
  ADD r3,r1,r0
ph_l:
  SHR r5,r3,28
  SHL r3,r3,4
  MOVI r6,10
  CMP r5,r6
  MOVI r7,48
  MOVI[GE] r7,55
  ADD r7,r7,r5
  PUTC r7
  SUB r2,r2,r13
  CMP r2,r0
  JMP[NE] @ph_l
  RET
.org 0x8000
.include ".a64_q8_data.nas"

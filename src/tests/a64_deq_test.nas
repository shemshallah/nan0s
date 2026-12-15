; a64_deq_test.nas - generic Q8 row dequant (18 blocks, 576 f32).
.org 0
JMP @main
.org 0x1000
cbuf:
 .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.org 0x2000
.include "../translate/a64_q8.nas"
main:
  MOVI r13,1
  MOVI r14,0x7000
  LA r2,@cbuf
  SHL r2,r2,2
  CALL @a64_emit_q8deq
  CODELEN r1
  MOVI r1,0x5000
  SHL r1,r1,16
  MOVI r3,0x9000
  MOVI r4,18
  LA r2,@cbuf
  SHL r2,r2,2
  EXECN r2
  MOVI r6,0
cmp:
  MOVI r1,0x9000
  ADD r1,r1,r6
  LD r1,r1,0
  LA r2,@g_e
  ADD r2,r2,r6
  LD r2,r2,0
  CMP r1,r2
  JMP[NE] @fail
  ADD r6,r6,r13
  MOVI r1,576
  CMP r6,r1
  JMP[NE] @cmp
  MOVI r1,79
  PUTC r1
  HALT
fail:
  ST r6,r0,0x6F20
  MOVI r1,0x9000
  ADD r1,r1,r6
  LD r1,r1,0
  ST r1,r0,0x6F21
  LA r1,@g_e
  ADD r1,r1,r6
  LD r1,r1,0
  ST r1,r0,0x6F22
  MOVI r1,70
  PUTC r1
  MOVI r1,32
  PUTC r1
  LD r1,r0,0x6F20
  CALL @puthex
  MOVI r1,32
  PUTC r1
  LD r1,r0,0x6F21
  CALL @puthex
  MOVI r1,32
  PUTC r1
  LD r1,r0,0x6F22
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
g_e:
.include ".a64_deq_data.nas"

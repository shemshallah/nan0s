.org 0
JMP @main
.org 0x2000
main:
  MOVI r13,1
  MOVI r14,0x7000
  MOVI r1,0x0200
  SHL r1,r1,16
  LA r2,0x12345678
  ST r2,r1,0
  LD r3,r1,0
  CMP r2,r3
  JMP[NE] @fail
  MOVI r1,0x0100
  SHL r1,r1,16
  LD r3,r1,0
  LA r2,0x46554747
  CMP r2,r3
  JMP[NE] @fail
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  MOVI r1,32
  PUTC r1
  MOVI r1,0x0100
  SHL r1,r1,16
  LD r1,r1,0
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
; a64_mem_test.nas - widened A64 guest window and QEMU preload transport.
; Writes/reads guest word 0x02000000 (physical 0x54000000) and reads the
; preloaded GGUF magic at guest word 0x01000000 (physical 0x4C000000).

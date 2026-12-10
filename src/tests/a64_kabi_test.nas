; a64_kabi_test.nas - KABI port window, ADDRH banks and CPU/AP reads on A64.
; Prints 'P' on success or the failing check's letter.
.org 0
JMP @main
.org 0x1000
main:
  MOVI r13,1
  LA r14,0x80000

  ; 1 config port round-trip (0x4E01 kframe)
  MOVI r12,65
  MOVI r1,0x4E01
  MOVI r2,0x1234
  OUTL r2,r1
  INL r3,r1
  MOVI r4,0x1234
  CMP r3,r4
  JMP[NE] @fail

  ; 2 CPU id is 0
  MOVI r12,66
  MOVI r1,0x4E08
  INL r3,r1
  CMP r3,r0
  JMP[NE] @fail

  ; 3 AP bitmap and CPU count are 1 on a single core
  MOVI r12,67
  MOVI r1,0x4E0E
  INL r3,r1
  MOVI r4,1
  CMP r3,r4
  JMP[NE] @fail
  MOVI r1,0x4E0F
  INL r3,r1
  MOVI r4,1
  CMP r3,r4
  JMP[NE] @fail

  ; 4 an unwritten port reads 0
  MOVI r12,68
  MOVI r1,0x4E1A
  INL r3,r1
  CMP r3,r0
  JMP[NE] @fail

  ; 5 ADDRH reads back
  MOVI r12,69
  MOVI r1,0x4E15
  MOVI r2,1
  OUTL r2,r1
  INL r3,r1
  MOVI r4,1
  CMP r3,r4
  JMP[NE] @fail

  ; 6 bank 1 round-trip and low-bank isolation
  MOVI r12,70
  MOVI r1,0x4E15
  MOVI r2,0
  OUTL r2,r1
  LA r5,0x40
  MOVI r6,0x1111
  ST r6,r5,0
  MOVI r1,0x4E15
  MOVI r2,1
  OUTL r2,r1
  MOVI r6,0xCAFE
  MOVHI r6,0xBABE
  ST r6,r5,0
  LD r7,r5,0
  MOVI r4,0xCAFE
  MOVHI r4,0xBABE
  CMP r7,r4
  JMP[NE] @fail
  MOVI r12,71
  MOVI r1,0x4E15
  MOVI r2,0
  OUTL r2,r1
  LD r7,r5,0
  MOVI r4,0x1111
  CMP r7,r4
  JMP[NE] @fail

  MOVI r12,72
  MOVI r1,80
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  ADD r1,r12,r0
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

; a64_atomic_test.nas - real KABI CAS/fetch-add/fence on the A64 core.
; Descriptor ABI: CAS {addr,expected,new} -> old payload;
;                 FADD {addr,delta}       -> old payload.
.org 0
JMP @main
.org 0x1000
main:
  MOVI r13,1
  LA r14,0x80000
  LA r5,0x50000
  ; target = 0x1234
  MOVI r6,0x1234
  ST r6,r5,0
  ST r5,r14,0
  MOVI r7,0x1234
  ST r7,r14,1
  MOVI r8,0x5678
  ST r8,r14,2
  MOVI r1,0x4E0B
  OUTL r14,r1
  INL r3,r1
  MOVI r4,0x1234
  CMP r3,r4
  JMP[NE] @failA
  LD r7,r5,0
  MOVI r4,0x5678
  CMP r7,r4
  JMP[NE] @failB
  ; failed CAS must leave the word and return the current payload
  ST r5,r14,0
  MOVI r7,0x1234
  ST r7,r14,1
  MOVI r8,0x9999
  ST r8,r14,2
  MOVI r1,0x4E0B
  OUTL r14,r1
  INL r3,r1
  MOVI r4,0x5678
  CMP r3,r4
  JMP[NE] @failC
  LD r7,r5,0
  MOVI r4,0x5678
  CMP r7,r4
  JMP[NE] @failD
  ; fetch-add 5 to 10
  MOVI r6,10
  ST r6,r5,0
  ST r5,r14,0
  MOVI r7,5
  ST r7,r14,1
  MOVI r1,0x4E0C
  OUTL r14,r1
  INL r3,r1
  MOVI r4,10
  CMP r3,r4
  JMP[NE] @failE
  LD r7,r5,0
  MOVI r4,15
  CMP r7,r4
  JMP[NE] @failF
  ; fence writes 0 to the result port
  MOVI r1,0x4E0D
  OUTL r0,r1
  INL r3,r1
  CMP r3,r0
  JMP[NE] @failG
  MOVI r1,80
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
failA: MOVI r12,65
  JMP @fail
failB: MOVI r12,66
  JMP @fail
failC: MOVI r12,67
  JMP @fail
failD: MOVI r12,68
  JMP @fail
failE: MOVI r12,69
  JMP @fail
failF: MOVI r12,70
  JMP @fail
failG: MOVI r12,71
  JMP @fail
fail:
  MOVI r1,70
  PUTC r1
  ADD r1,r12,r0
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

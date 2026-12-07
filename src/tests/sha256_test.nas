; sha256_test.nas - generated. NIST SHA-256 vectors.
.org 0
JMP @main
.org 0x1000
.include "../lib/sha256.nas"
main:
  MOVI r13,1
  LA r14,0x300000
  LA r1,@m0
  MOVI r2,0
  LA r3,@d0
  CALL @sha256
  LA r3,@d0
  LA r6,@e0
  MOVI r7,0
c0:
  MOVI r8,32
  CMP r7,r8
  JMP[GE] @ok0
  ADD r9,r3,r7
  LD r10,r9,0
  ADD r11,r6,r7
  LD r12,r11,0
  CMP r10,r12
  JMP[NE] @fail
  ADD r7,r7,r13
  JMP @c0
ok0:
  LA r1,@m1
  MOVI r2,3
  LA r3,@d0
  CALL @sha256
  LA r3,@d0
  LA r6,@e1
  MOVI r7,0
c1:
  MOVI r8,32
  CMP r7,r8
  JMP[GE] @ok1
  ADD r9,r3,r7
  LD r10,r9,0
  ADD r11,r6,r7
  LD r12,r11,0
  CMP r10,r12
  JMP[NE] @fail
  ADD r7,r7,r13
  JMP @c1
ok1:
  LA r1,@m2
  MOVI r2,56
  LA r3,@d0
  CALL @sha256
  LA r3,@d0
  LA r6,@e2
  MOVI r7,0
c2:
  MOVI r8,32
  CMP r7,r8
  JMP[GE] @ok2
  ADD r9,r3,r7
  LD r10,r9,0
  ADD r11,r6,r7
  LD r12,r11,0
  CMP r10,r12
  JMP[NE] @fail
  ADD r7,r7,r13
  JMP @c2
ok2:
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
e0:
 .word 227,176,196,66,152,252,28,20,154,251,244,200,153,111,185,36
 .word 39,174,65,228,100,155,147,76,164,149,153,27,120,82,184,85
e1:
 .word 186,120,22,191,143,1,207,234,65,65,64,222,93,174,34,35
 .word 176,3,97,163,150,23,122,156,180,16,255,97,242,0,21,173
e2:
 .word 36,141,106,97,210,6,56,184,229,192,38,147,12,62,96,57
 .word 163,60,228,89,100,255,33,103,246,236,237,212,25,219,6,193
m0:

m1:
 .word 97,98,99
m2:
 .word 97,98,99,100,98,99,100,101,99,100,101,102,100,101,102,103
 .word 101,102,103,104,102,103,104,105,103,104,105,106,104,105,106,107
 .word 105,106,107,108,106,107,108,109,107,108,109,110,108,109,110,111
 .word 109,110,111,112,110,111,112,113
d0:
 .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; hex_test.nas - generated. hex text <-> bytes round trip.
.org 0
JMP @main
.org 0x1000
.include "../lib/hex.nas"
main:
  MOVI r13,1
  LA r14,0x300000
  LA r1,@htxt
  MOVI r2,64
  LA r3,@buf
  CALL @hex_parse
  MOVI r5,32
  CMP r1,r5
  JMP[NE] @fail
  MOVI r7,0
c1:
  MOVI r10,32
  CMP r7,r10
  JMP[GE] @emit
  LA r8,@buf
  ADD r8,r8,r7
  LD r9,r8,0
  LA r10,@exp
  ADD r10,r10,r7
  LD r11,r10,0
  CMP r9,r11
  JMP[NE] @fail
  ADD r7,r7,r13
  JMP @c1
emit:
  LA r1,@buf
  MOVI r2,32
  LA r3,@out
  CALL @hex_emit
  MOVI r5,64
  CMP r1,r5
  JMP[NE] @fail
  MOVI r7,0
c2:
  MOVI r10,64
  CMP r7,r10
  JMP[GE] @ok
  LA r8,@out
  ADD r8,r8,r7
  LD r9,r8,0
  LA r10,@htxt
  ADD r10,r10,r7
  LD r11,r10,0
  CMP r9,r11
  JMP[NE] @fail
  ADD r7,r7,r13
  JMP @c2
ok:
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
htxt:
 .word 48,48,49,49,50,50,51,51,52,52,53,53,54,54,55,55
 .word 56,56,57,57,97,97,98,98,99,99,100,100,101,101,102,102
 .word 48,48,49,49,50,50,51,51,52,52,53,53,54,54,55,55
 .word 56,56,57,57,97,97,98,98,99,99,100,100,101,101,102,102
exp:
 .word 0,17,34,51,68,85,102,119,136,153,170,187,204,221,238,255
 .word 0,17,34,51,68,85,102,119,136,153,170,187,204,221,238,255
buf:
 .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
out:
 .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

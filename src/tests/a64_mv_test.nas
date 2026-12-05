; a64_mv_test.nas - native NEON Q4xQ8 row GEMV with per-block scales.
; Fixture: 2 rows x 2 chunks, packed at 0x43D90000.  Weights +1..-8 and
; four distinct Q4/Q8 scales per chunk.  Expected rows: -156.0, -1504.0.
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
  MOVI r1,0x43D9
  SHL r1,r1,16
  LA r2,@cbuf
  SHL r2,r2,2
  ADD r3,r1,r0
  MOVI r5,320
  ADD r3,r3,r5
  MOVI r4,0x9000
  MOVI r5,2
  MOVI r6,2
  CALL @a64_emit_q4mv
  CODELEN r1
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
  MOVI r1,2
  CMP r6,r1
  JMP[NE] @cmp
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,0x9000
  LD r1,r1,0
  CALL @puthex
  MOVI r1,32
  PUTC r1
  MOVI r1,0x9001
  LD r1,r1,0
  CALL @puthex
  MOVI r1,32
  PUTC r1
  LA r1,@g_e
  LD r1,r1,0
  CALL @puthex
  MOVI r1,32
  PUTC r1
  LA r1,@g_e
  LD r1,r1,1
  CALL @puthex
  MOVI r1,10
  PUTC r1
  MOVI r1,70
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
 .word 0xC31C0000,0x45120000

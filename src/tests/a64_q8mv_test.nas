; a64_q8mv_test.nas - native Q8xQ8 GEMV on token_embd.weight (64 rows).
; The arena is packed by tools/mk_native_arena.py and loaded at 0x50000000;
; synthetic Q8 acts follow at +46080.  All 64 rows are compared.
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
  MOVI r1,0x5000
  SHL r1,r1,16
  LA r2,@cbuf
  SHL r2,r2,2
  MOVI r3,0x5000
  SHL r3,r3,16
  MOVI r5,0xB400
  ADD r3,r3,r5
  MOVI r4,0x9000
  MOVI r5,64
  MOVI r6,5
  CALL @a64_emit_q8mv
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
  MOVI r1,64
  CMP r6,r1
  JMP[NE] @cmp
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT
.org 0x8000
g_e:
.include ".a64_q8mv_data.nas"

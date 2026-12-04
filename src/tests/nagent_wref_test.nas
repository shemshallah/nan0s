; nagent_wref_test.nas - shared weight-root refcounts across fork.
.org 0
JMP @main
.include "../lib/nagent.nas"
main:
  MOVI r13,1
  MOVI r14,0x7000
  CALL @nagent_init
  MOVI r1,0
  MOVI r2,0
  MOVI r3,0
  CALL @nagent_create
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,1
  LA r2,0x1234
  MOVI r3,0
  CALL @nagent_roots
  CMP r1,r0
  JMP[NE] @fail
  LA r1,0x1234
  CALL @nagent_wref
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,1
  MOVI r2,1
  MOVI r3,0
  CALL @nagent_fork
  MOVI r2,2
  CMP r1,r2
  JMP[NE] @fail
  LA r1,0x1234
  CALL @nagent_wref
  MOVI r2,2
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,2
  CALL @nagent_record
  LD r1,r1,#NAG_WROOT_F
  LA r2,0x1234
  CMP r1,r2
  JMP[NE] @fail
  LA r1,0x9999
  CALL @nagent_wref
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

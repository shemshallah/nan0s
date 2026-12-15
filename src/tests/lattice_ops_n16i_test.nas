; lattice_ops_n16i_test.nas - run src/tests/lattice_ops_test.nas inside n16i.
; Driver at word 0, guest window at word 8192 (mask 8191).  The guest code is
; the same FLIP/LSTEP matrix as lattice_ops_test.nas; P/F goes to COM1.
JMP @drv
.include "../tools/n16i.nas"
drv:
  MOVI r13,1
  MOVI r1,@gmain
  MOVI r2,8192
  MOVI r3,8191
  CALL @n16i_run
  HALT
.org 8192
gmain:
  MOVI r13,1
  MOVI r8,0x12345678
  MOVI r2,0x100
  MOVI r3,0
next_class:
  MOVI r5,3
  BOOL.8 r6,r3,r5
  SHL r6,r6,2
  SHR r7,r3,2
  BOOL.14 r4,r6,r7
  STW r8,r2,r3
  FLIP r2,0
  LDN r5,r2,0
  CMP r5,r4
  JMP[NE] @fail
  LD r6,r2,0
  CMP r6,r8
  JMP[NE] @fail
  MOVI r7,0
  LSTEP r9,r2,r7
  MOVI r10,1
  BOOL.8 r10,r4,r10
  CMP r9,r10
  JMP[NE] @fail
  MOVI r7,1
  LSTEP r9,r2,r7
  SHR r10,r4,1
  MOVI r11,1
  BOOL.8 r10,r10,r11
  CMP r9,r10
  JMP[NE] @fail
  MOVI r7,2
  LSTEP r9,r2,r7
  SHR r10,r4,2
  MOVI r11,1
  BOOL.8 r10,r10,r11
  CMP r9,r10
  JMP[NE] @fail
  MOVI r7,3
  LSTEP r9,r2,r7
  SHR r10,r4,3
  MOVI r11,1
  BOOL.8 r10,r10,r11
  CMP r9,r10
  JMP[NE] @fail
  ADD r3,r3,r13
  MOVI r5,16
  CMP r3,r5
  JMP[NE] @next_class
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

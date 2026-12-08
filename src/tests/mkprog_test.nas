; mkprog_test.nas - named program-file store format, find, add and limits.
.org 0
JMP @main
.org 0x1000
.include "../lib/mkprog.nas"

main:
  MOVI r13,1
  LA r14,0x8000

  LA r1,0x10000
  MOVI r2,4
  CALL @mkprog_format
  CMP r1,r0
  JMP[NE] @fail

  ; alpha: 3 words, entry pc 0
  LA r1,0x10000
  LA r2,@name_alpha
  SHL r2,r2,2
  MOVI r3,5
  LA r4,@alpha
  MOVI r5,3
  MOVI r6,0
  LA r7,0x20000
  CALL @mkprog_add
  CMP r1,r0
  JMP[NE] @fail

  ; beta: 2 words, entry pc 1
  LA r1,0x10000
  LA r2,@name_beta
  SHL r2,r2,2
  MOVI r3,4
  LA r4,@beta
  MOVI r5,2
  MOVI r6,1
  LA r7,0x20000
  CALL @mkprog_add
  CMP r1,r0
  JMP[NE] @fail

  ; duplicate name is rejected with status 3
  LA r1,0x10000
  LA r2,@name_alpha
  SHL r2,r2,2
  MOVI r3,5
  LA r4,@alpha
  MOVI r5,3
  MOVI r6,0
  LA r7,0x20000
  CALL @mkprog_add
  MOVI r2,3
  CMP r1,r2
  JMP[NE] @fail

  ; find alpha and check every field plus the payload
  LA r1,0x10000
  LA r2,@name_alpha
  SHL r2,r2,2
  MOVI r3,5
  CALL @mkprog_find
  CMP r1,r0
  JMP[EQ] @fail
  LD r4,r1,0
  MOVI r5,5
  CMP r4,r5
  JMP[NE] @fail
  LD r4,r1,1
  MOVI r5,3
  CMP r4,r5
  JMP[NE] @fail
  LD r4,r1,3
  CMP r4,r0
  JMP[NE] @fail
  LD r4,r1,2
  LD r5,r4,0
  LA r6,0x11111111
  CMP r5,r6
  JMP[NE] @fail
  LD r5,r4,1
  LA r6,0x22222222
  CMP r5,r6
  JMP[NE] @fail
  LD r5,r4,2
  LA r6,0x33333333
  CMP r5,r6
  JMP[NE] @fail

  ; get beta returns payload/count/pc
  LA r1,0x10000
  LA r2,@name_beta
  SHL r2,r2,2
  MOVI r3,4
  CALL @mkprog_get
  CMP r1,r0
  JMP[EQ] @fail
  MOVI r4,2
  CMP r2,r4
  JMP[NE] @fail
  MOVI r4,1
  CMP r3,r4
  JMP[NE] @fail
  LD r4,r1,0
  LA r5,0xABCDEF01
  CMP r4,r5
  JMP[NE] @fail

  ; missing name
  LA r1,0x10000
  LA r2,@name_missing
  SHL r2,r2,2
  MOVI r3,7
  CALL @mkprog_find
  CMP r1,r0
  JMP[NE] @fail

  ; 16-byte name is accepted
  LA r1,0x10000
  LA r2,@name_long16
  SHL r2,r2,2
  MOVI r3,16
  LA r4,@gamma
  MOVI r5,1
  MOVI r6,0
  LA r7,0x20000
  CALL @mkprog_add
  CMP r1,r0
  JMP[NE] @fail

  ; 17-byte name is rejected with status 1
  LA r1,0x10000
  LA r2,@name_long17
  SHL r2,r2,2
  MOVI r3,17
  LA r4,@gamma
  MOVI r5,1
  MOVI r6,0
  LA r7,0x20000
  CALL @mkprog_add
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail

  ; limit check: a new name whose payload would cross the limit
  LA r1,0x10000
  LA r2,@name_missing
  SHL r2,r2,2
  MOVI r3,7
  LA r4,@beta
  MOVI r5,2
  MOVI r6,0
  LA r7,0x10010
  CALL @mkprog_add
  MOVI r2,4
  CMP r1,r2
  JMP[NE] @fail

  ; one more entry fills the four slots
  LA r1,0x10000
  LA r2,@name_delta
  SHL r2,r2,2
  MOVI r3,5
  LA r4,@delta
  MOVI r5,1
  MOVI r6,0
  LA r7,0x20000
  CALL @mkprog_add
  CMP r1,r0
  JMP[NE] @fail

  ; fifth entry is full
  LA r1,0x10000
  LA r2,@name_eps
  SHL r2,r2,2
  MOVI r3,7
  LA r4,@delta
  MOVI r5,1
  MOVI r6,0
  LA r7,0x20000
  CALL @mkprog_add
  MOVI r2,2
  CMP r1,r2
  JMP[NE] @fail

  ; header count is four and next advanced past every payload word
  LA r2,0x10000
  LD r1,r2,1
  MOVI r3,4
  CMP r1,r3
  JMP[NE] @fail
  LD r1,r2,3
  MOVI r3,16
  ADD r2,r2,r3
  MOVI r3,64
  ADD r2,r2,r3
  MOVI r3,7
  ADD r2,r2,r3
  CMP r1,r2
  JMP[NE] @fail

  ; a wiped header is not a store
  LA r2,0x10000
  ST r0,r2,0
  LA r1,0x10000
  LA r2,@name_alpha
  SHL r2,r2,2
  MOVI r3,5
  CALL @mkprog_find
  CMP r1,r0
  JMP[NE] @fail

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

name_alpha:
 .str "alpha"
name_beta:
 .str "beta"
name_delta:
 .str "delta"
name_eps:
 .str "epsilon"
name_missing:
 .str "missing"
name_long16:
 .str "abcdefghijklmnop"
name_long17:
 .str "abcdefghijklmnopq"
alpha:
 .word 0x11111111,0x22222222,0x33333333
beta:
 .word 0xABCDEF01,0x13579BDF
gamma:
 .word 0xCAFEBABE
delta:
 .word 0x0BADF00D

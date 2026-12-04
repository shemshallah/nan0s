; nagent_chain_test.nas - append-only checkpoint hash chain.
;
; Three checkpoints must link prev_hash -> hash.  An older epoch cannot be
; restored after a newer one, an equal-epoch tampered hash is rejected, and a
; valid copy of the newest checkpoint restores.
.org 0
JMP @main
.include "../lib/nagent.nas"
.equ S1 0x100000
.equ S2 0x101000
.equ S3 0x102000
.equ S4 0x103000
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
  LA r2,#S1
  MOVI r3,128
  CALL @nagent_checkpoint
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  LA r3,#S1
  LD r1,r3,#CK_EPOCH
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r3,#CK_PREV
  CMP r1,r0
  JMP[NE] @fail
  LD r10,r3,#CK_HASH

  MOVI r1,1
  MOVI r2,100
  MOVI r3,0
  CALL @nagent_budget_set
  MOVI r1,1
  LA r2,#S2
  MOVI r3,128
  CALL @nagent_checkpoint
  MOVI r2,2
  CMP r1,r2
  JMP[NE] @fail
  LA r3,#S2
  LD r1,r3,#CK_PREV
  CMP r1,r10
  JMP[NE] @fail
  LD r11,r3,#CK_HASH

  MOVI r1,1
  MOVI r2,200
  MOVI r3,0
  CALL @nagent_budget_set
  MOVI r1,1
  LA r2,#S3
  MOVI r3,128
  CALL @nagent_checkpoint
  MOVI r2,3
  CMP r1,r2
  JMP[NE] @fail
  LA r3,#S3
  LD r1,r3,#CK_PREV
  CMP r1,r11
  JMP[NE] @fail

  ; copy S3 -> S4
  LA r4,#S4
  LA r5,#S3
  MOVI r6,128
cp:
  LD r7,r5,0
  ST r7,r4,0
  ADD r4,r4,r13
  ADD r5,r5,r13
  SUB r6,r6,r13
  CMP r6,r0
  JMP[NE] @cp

  ; tamper the S3 prev link and reseal: equal epoch hash mismatch
  LA r3,#S3
  MOVI r2,0xDEAD
  ST r2,r3,#CK_PREV
  ADD r1,r3,r0
  MOVI r2,128
  CALL @nagent_ck_seal
  CMP r1,r0
  JMP[EQ] @fail
  LA r1,#S3
  MOVI r2,128
  CALL @nagent_restore
  CMP r1,r0
  JMP[NE] @fail

  ; older epochs are stale after epoch 3
  LA r1,#S1
  MOVI r2,128
  CALL @nagent_restore
  CMP r1,r0
  JMP[NE] @fail
  LA r1,#S2
  MOVI r2,128
  CALL @nagent_restore
  CMP r1,r0
  JMP[NE] @fail

  ; the valid newest copy restores
  LA r1,#S4
  MOVI r2,128
  CALL @nagent_restore
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,1
  CALL @nagent_record
  LD r1,r1,#NAG_BUDGET_F
  MOVI r2,200
  CMP r1,r2
  JMP[NE] @fail

  ; equal epoch + matching hash is idempotent
  LA r1,#S4
  MOVI r2,128
  CALL @nagent_restore
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail

  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

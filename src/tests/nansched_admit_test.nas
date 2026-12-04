; nansched_admit_test.nas - speculative admission + deadline-miss parking.
;
; Three reserved classes: interactive (cap 6), batch (cap 4) and speculative
; (cap 2).  An admitted call charges its class; a speculative call cannot use
; the interactive reserve.  A running admitted call that misses its deadline
; is parked, releases its reserved ticks, and can be re-admitted later.
;
; The gate emits exactly O.  A failure prints one tag and halts.

.equ CTX       0x20000
.equ OPS       0x20800
.equ ARENA     0x21000
.equ TABLE     0x22000
.equ STACK     0x7000
.equ TMP       0x7F00

.org 0
JMP @main
.include "../lib/nansched_mp.nas"

main:
MOVI r13,1
MOVI r14,#STACK
CALL @sim_ops
CALL @init_ctx

; ---- caps: interactive 6, batch 4, speculative 2; used starts at 0
LA r3,#TABLE
MOVI r4,6
ST r4,r3,0
MOVI r4,4
ST r4,r3,1
MOVI r4,2
ST r4,r3,2
ST r0,r3,3
ST r0,r3,4
ST r0,r3,5
LA r1,#CTX
LA r2,#TABLE
CALL @nsched_admit_table
MOVI r2,0
MOVI r3,300
CALL @chk

; ---- task0 is admitted interactive with 4 ticks
MOVI r2,0
MOVI r3,0
CALL @task
LA r1,#CTX
MOVI r2,0
MOVI r3,0
MOVI r4,4
CALL @nsched_admit
MOVI r2,0
MOVI r3,301
CALL @chk
LA r1,#CTX
MOVI r2,0
LA r3,#TMP
CALL @nsched_admit_get
MOVI r2,0
MOVI r3,302
CALL @chk
LA r3,#TMP
LD r1,r3,0
MOVI r2,0
MOVI r3,303
CALL @chk
LA r3,#TMP
LD r1,r3,1
MOVI r2,4
MOVI r3,304
CALL @chk
LA r3,#TMP
LD r1,r3,2
MOVI r2,1
MOVI r3,305
CALL @chk
LA r3,#TABLE
LD r1,r3,3
MOVI r2,4
MOVI r3,306
CALL @chk

; ---- another interactive 3 ticks would exceed the 6-tick reserve
MOVI r2,1
MOVI r3,0
CALL @task
LA r1,#CTX
MOVI r2,1
MOVI r3,0
MOVI r4,3
CALL @nsched_admit
MOVI r2,2
MOVI r3,307
CALL @chk
LA r3,#TABLE
LD r1,r3,3
MOVI r2,4
MOVI r3,308
CALL @chk
LA r1,#CTX
MOVI r2,1
LA r3,#TMP
CALL @nsched_admit_get
MOVI r2,0
MOVI r3,309
CALL @chk
LA r3,#TMP
LD r1,r3,2
MOVI r2,0
MOVI r3,310
CALL @chk

; ---- speculative 3 is rejected by its 2-tick reserve, 2 is admitted
MOVI r2,2
MOVI r3,0
CALL @task
LA r1,#CTX
MOVI r2,2
MOVI r3,2
MOVI r4,3
CALL @nsched_admit
MOVI r2,2
MOVI r3,311
CALL @chk
LA r1,#CTX
MOVI r2,2
MOVI r3,2
MOVI r4,2
CALL @nsched_admit
MOVI r2,0
MOVI r3,312
CALL @chk
LA r3,#TABLE
LD r1,r3,5
MOVI r2,2
MOVI r3,313
CALL @chk
; speculative use must not consume the interactive reserve
LA r3,#TABLE
LD r1,r3,3
MOVI r2,4
MOVI r3,314
CALL @chk

; ---- task3 speculative 1 is rejected while task2 holds both ticks
MOVI r2,3
MOVI r3,0
CALL @task
LA r1,#CTX
MOVI r2,3
MOVI r3,2
MOVI r4,1
CALL @nsched_admit
MOVI r2,2
MOVI r3,315
CALL @chk

; ---- release task2 and admit task3
LA r1,#CTX
MOVI r2,2
CALL @nsched_admit_release
MOVI r2,0
MOVI r3,316
CALL @chk
LA r3,#TABLE
LD r1,r3,5
MOVI r2,0
MOVI r3,317
CALL @chk
LA r1,#CTX
MOVI r2,2
LA r3,#TMP
CALL @nsched_admit_get
MOVI r2,0
MOVI r3,318
CALL @chk
LA r3,#TMP
LD r1,r3,2
MOVI r2,0
MOVI r3,319
CALL @chk
LA r1,#CTX
MOVI r2,3
MOVI r3,2
MOVI r4,1
CALL @nsched_admit
MOVI r2,0
MOVI r3,320
CALL @chk
LA r3,#TABLE
LD r1,r3,5
MOVI r2,1
MOVI r3,321
CALL @chk

; ---- task4 fills the interactive reserve to 6 and misses its deadline
MOVI r2,4
MOVI r3,0
CALL @task
LA r1,#CTX
MOVI r2,4
MOVI r3,0
MOVI r4,2
CALL @nsched_admit
MOVI r2,0
MOVI r3,322
CALL @chk
LA r1,#CTX
MOVI r2,4
MOVI r3,1
CALL @nsched_deadline
MOVI r2,0
MOVI r3,323
CALL @chk
LA r1,#CTX
MOVI r2,0
MOVI r3,4
CALL @nsched_push
MOVI r2,0
MOVI r3,324
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_pop
MOVI r2,4
MOVI r3,325
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_tick
MOVI r2,0
MOVI r3,326
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_tick
MOVI r2,1
MOVI r3,327
CALL @chk
LA r1,#CTX
MOVI r2,4
LA r3,#TMP
CALL @nsched_admit_get
MOVI r2,0
MOVI r3,328
CALL @chk
LA r3,#TMP
LD r1,r3,2
MOVI r2,2
MOVI r3,329
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_current
MOVI r2,0xFFFF
MOVI r3,330
CALL @chk
LA r3,#TABLE
LD r1,r3,3
MOVI r2,4
MOVI r3,331
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_qlen
MOVI r2,0
MOVI r3,332
CALL @chk

; ---- resume the parked call and start it again
LA r1,#CTX
MOVI r2,4
CALL @nsched_admit_resume
MOVI r2,0
MOVI r3,333
CALL @chk
LA r3,#TABLE
LD r1,r3,3
MOVI r2,6
MOVI r3,334
CALL @chk
LA r1,#CTX
MOVI r2,4
LA r3,#TMP
CALL @nsched_admit_get
MOVI r2,0
MOVI r3,335
CALL @chk
LA r3,#TMP
LD r1,r3,2
MOVI r2,1
MOVI r3,336
CALL @chk
LA r1,#CTX
MOVI r2,0
MOVI r3,4
CALL @nsched_push
MOVI r2,0
MOVI r3,337
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_qlen
MOVI r2,1
MOVI r3,338
CALL @chk

; ---- release the final reservation
LA r1,#CTX
MOVI r2,4
CALL @nsched_admit_release
MOVI r2,0
MOVI r3,339
CALL @chk
LA r3,#TABLE
LD r1,r3,3
MOVI r2,4
MOVI r3,340
CALL @chk
LA r1,#CTX
MOVI r2,4
LA r3,#TMP
CALL @nsched_admit_get
MOVI r2,0
MOVI r3,341
CALL @chk
LA r3,#TMP
LD r1,r3,2
MOVI r2,0
MOVI r3,342
CALL @chk

MOVI r1,79
PUTC r1
HALT

; ---------------------------------------------------------------------------
; init_ctx: one CPU, 6 tasks x 28 words.
init_ctx:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r1,#CTX
  MOVI r2,1
  LA r3,#ARENA
  MOVI r4,28
  MOVI r5,6
  LA r6,#OPS
  CALL @nsched_init
  MOVI r2,0
  MOVI r3,343
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; task r2=id r3=home r4=aff r5=budget r6=deadline.
task:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r1,#CTX
  CALL @nsched_task_add
  MOVI r2,0
  MOVI r3,344
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; chk r1=actual r2=expected r3=tag.
chk:
  CMP r1,r2
  JMP[EQ] @chk_ok
  ADD r1,r3,r0
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
chk_ok:
  MOVI r1,0
  RET

; ---------------------------------------------------------------------------
; Single-thread atomic shim with nansmp value semantics.
sim_ops:
  LA r3,#OPS
  LA r4,@sim_cas
  ST r4,r3,#NSD_OP_CAS
  LA r4,@sim_fadd
  ST r4,r3,#NSD_OP_FADD
  LA r4,@sim_fence
  ST r4,r3,#NSD_OP_FENCE
  LA r4,@sim_lock
  ST r4,r3,#NSD_OP_LOCK
  LA r4,@sim_unlock
  ST r4,r3,#NSD_OP_UNLOCK
  LA r4,@sim_ipi
  ST r4,r3,#NSD_OP_IPI
  RET
sim_cas:
  LD r4,r1,0
  CMP r4,r2
  JMP[NE] @sim_cas_out
  ST r3,r1,0
sim_cas_out:
  ADD r1,r4,r0
  RET
sim_fadd:
  LD r4,r1,0
  ADD r5,r4,r2
  ST r5,r1,0
  ADD r1,r4,r0
  RET
sim_fence:
  MOVI r1,0
  RET
sim_lock:
  LD r2,r1,0
  CMP r2,r0
  JMP[NE] @sim_lock_busy
  MOVI r2,1
  ST r2,r1,0
  MOVI r1,0
  RET
sim_lock_busy:
  MOVI r1,1
  RET
sim_unlock:
  ST r0,r1,0
  MOVI r1,0
  RET
sim_ipi:
  MOVI r1,0
  RET

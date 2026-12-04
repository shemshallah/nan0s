; nansched_aff_test.nas - 4096-bit affinity with a 32-CPU fast path.
;
; Proves:
;   - NC_NODE-derived masks build the low 32-bit word and the 128-word bitmap;
;   - CPU<32 keeps using the single-word fast path;
;   - a high bit (CPU 4095) is addressable and queryable;
;   - push honors both words, and steal honors the thief's extended affinity.
;
; The gate emits exactly O.  A failure prints one tag and halts.

.equ CTX       0x20000
.equ OPS       0x20800
.equ ARENA     0x21000
.equ BITMAP0   0x23000
.equ BITMAP1   0x23100
.equ BITMAP2   0x23200
.equ STACK     0x7000
.equ TMP       0x7F00
.equ CPUS      64
.equ NC_NODE   21

.org 0
JMP @main
.include "../lib/nansched_mp.nas"

main:
MOVI r13,1
MOVI r14,#STACK
CALL @sim_ops
CALL @init_ctx
CALL @node_init

; ---- task0: CPUs with NC_NODE == 1 (32..63 initially)
MOVI r2,0
MOVI r3,0
MOVI r4,1
MOVI r5,100
MOVI r6,0
CALL @task
LA r1,#CTX
MOVI r2,0
MOVI r3,1
LA r4,#BITMAP0
CALL @nsched_affinity_nc
MOVI r2,0
MOVI r3,260
CALL @chk
LA r1,#CTX
MOVI r2,0
MOVI r3,5
CALL @nsched_affinity_get
MOVI r2,0
MOVI r3,261
CALL @chk
LA r1,#CTX
MOVI r2,0
MOVI r3,32
CALL @nsched_affinity_get
MOVI r2,1
MOVI r3,262
CALL @chk

; ---- move CPU5 to node 1 and rebuild: mask32 bit5 + bitmap word1
LA r1,#CTX
MOVI r2,5
CALL @nsd_nc
MOVI r3,1
ST r3,r1,#NC_NODE
LA r1,#CTX
MOVI r2,0
MOVI r3,1
LA r4,#BITMAP0
CALL @nsched_affinity_nc
MOVI r2,0
MOVI r3,263
CALL @chk
LA r1,#CTX
MOVI r2,0
MOVI r3,5
CALL @nsched_affinity_get
MOVI r2,1
MOVI r3,264
CALL @chk
LA r1,#CTX
MOVI r2,0
MOVI r3,4
CALL @nsched_affinity_get
MOVI r2,0
MOVI r3,265
CALL @chk
LA r1,#CTX
MOVI r2,0
MOVI r3,40
CALL @nsched_affinity_get
MOVI r2,1
MOVI r3,266
CALL @chk

; ---- push uses the mask32 and bitmap words
LA r1,#CTX
MOVI r2,0
MOVI r3,0
CALL @nsched_push
MOVI r2,1
MOVI r3,267
CALL @chk
LA r1,#CTX
MOVI r2,32
MOVI r3,0
CALL @nsched_push
MOVI r2,0
MOVI r3,268
CALL @chk
LA r1,#CTX
MOVI r2,32
CALL @nsched_qlen
MOVI r2,1
MOVI r3,269
CALL @chk
LA r1,#CTX
MOVI r2,32
CALL @nsched_peek
MOVI r2,0
MOVI r3,270
CALL @chk

; ---- task1: a fresh node-1 bitmap also allows CPU5
MOVI r2,1
MOVI r3,0
MOVI r4,1
MOVI r5,100
MOVI r6,0
CALL @task
LA r1,#CTX
MOVI r2,1
MOVI r3,1
LA r4,#BITMAP1
CALL @nsched_affinity_nc
MOVI r2,0
MOVI r3,271
CALL @chk
LA r1,#CTX
MOVI r2,5
MOVI r3,1
CALL @nsched_push
MOVI r2,0
MOVI r3,272
CALL @chk

; ---- task2: classic 32-CPU fast mask, no bitmap
MOVI r2,2
MOVI r3,0
MOVI r4,3
MOVI r5,100
MOVI r6,0
CALL @task
LA r1,#CTX
MOVI r2,2
MOVI r3,1
CALL @nsched_affinity_get
MOVI r2,1
MOVI r3,273
CALL @chk
LA r1,#CTX
MOVI r2,2
MOVI r3,2
CALL @nsched_affinity_get
MOVI r2,0
MOVI r3,274
CALL @chk
LA r1,#CTX
MOVI r2,2
MOVI r3,2
CALL @nsched_push
MOVI r2,1
MOVI r3,275
CALL @chk
LA r1,#CTX
MOVI r2,1
MOVI r3,2
CALL @nsched_push
MOVI r2,0
MOVI r3,276
CALL @chk

; ---- task3: only bit 4095
MOVI r2,3
MOVI r3,0
MOVI r4,1
MOVI r5,100
MOVI r6,0
CALL @task
LA r4,#BITMAP2
MOVI r5,128
MOVI r6,0
nsd_z3:
  CMP r6,r5
  JMP[GE] @nsd_z3_done
  ST r0,r4,0
  ADDI r4,r4,1
  ADDI r6,r6,1
  JMP @nsd_z3
nsd_z3_done:
  LA r4,#BITMAP2
  MOVI r5,127
  ADD r4,r4,r5
  LA r5,0x80000000
  ST r5,r4,0
LA r1,#CTX
MOVI r2,3
MOVI r3,0
LA r4,#BITMAP2
CALL @nsched_affinity_wide
MOVI r2,0
MOVI r3,277
CALL @chk
LA r1,#CTX
MOVI r2,3
MOVI r3,4095
CALL @nsched_affinity_get
MOVI r2,1
MOVI r3,278
CALL @chk
LA r1,#CTX
MOVI r2,3
MOVI r3,4094
CALL @nsched_affinity_get
MOVI r2,0
MOVI r3,279
CALL @chk
LA r1,#CTX
MOVI r2,3
MOVI r3,32
CALL @nsched_affinity_get
MOVI r2,0
MOVI r3,280
CALL @chk

; ---- steal: a task allowing CPU0 and CPU40 is stolen by CPU40
CALL @init_ctx
CALL @node_init
MOVI r2,0
MOVI r3,0
MOVI r4,3
MOVI r5,100
MOVI r6,0
CALL @task
LA r4,#BITMAP0
MOVI r5,128
MOVI r6,0
s0_z:
  CMP r6,r5
  JMP[GE] @s0_zd
  ST r0,r4,0
  ADDI r4,r4,1
  ADDI r6,r6,1
  JMP @s0_z
s0_zd:
  LA r4,#BITMAP0
  MOVI r5,1
  ST r5,r4,0
  ADDI r4,r4,1
  MOVI r5,0x100
  ST r5,r4,0
LA r1,#CTX
MOVI r2,0
MOVI r3,1
LA r4,#BITMAP0
CALL @nsched_affinity_wide
MOVI r2,0
MOVI r3,281
CALL @chk
LA r1,#CTX
MOVI r2,0
MOVI r3,0
CALL @nsched_push
MOVI r2,0
MOVI r3,282
CALL @chk
LA r1,#CTX
MOVI r2,40
CALL @nsched_steal
MOVI r2,0
MOVI r3,283
CALL @chk
LA r1,#CTX
MOVI r2,40
CALL @nsched_qlen
MOVI r2,1
MOVI r3,284
CALL @chk

; ---- steal deny: CPU0-only task cannot move to CPU40
CALL @init_ctx
CALL @node_init
MOVI r2,0
MOVI r3,0
MOVI r4,1
MOVI r5,100
MOVI r6,0
CALL @task
LA r4,#BITMAP1
MOVI r5,128
MOVI r6,0
s1_z:
  CMP r6,r5
  JMP[GE] @s1_zd
  ST r0,r4,0
  ADDI r4,r4,1
  ADDI r6,r6,1
  JMP @s1_z
s1_zd:
  LA r4,#BITMAP1
  MOVI r5,1
  ST r5,r4,0
LA r1,#CTX
MOVI r2,0
MOVI r3,1
LA r4,#BITMAP1
CALL @nsched_affinity_wide
MOVI r2,0
MOVI r3,285
CALL @chk
LA r1,#CTX
MOVI r2,0
MOVI r3,0
CALL @nsched_push
MOVI r2,0
MOVI r3,286
CALL @chk
LA r1,#CTX
MOVI r2,40
CALL @nsched_steal
MOVI r2,0xFFFF
MOVI r3,287
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_qlen
MOVI r2,1
MOVI r3,288
CALL @chk

MOVI r1,79
PUTC r1
HALT

; ---------------------------------------------------------------------------
; init_ctx: 64 logical CPUs, 4 tasks x 25 words.
init_ctx:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r1,#CTX
  MOVI r2,#CPUS
  LA r3,#ARENA
  MOVI r4,29
  MOVI r5,4
  LA r6,#OPS
  CALL @nsched_init
  MOVI r2,0
  MOVI r3,289
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; node_init: CPUs 0..31 -> node 0, CPUs 32..63 -> node 1.
node_init:
  ST r15,r14,0
  ADDI r14,r14,9
  MOVI r3,0
ninit_loop:
  MOVI r4,#CPUS
  CMP r3,r4
  JMP[GE] @ninit_done
  ST r3,r14,1
  LA r1,#CTX
  ADD r2,r3,r0
  CALL @nsd_nc
  LD r3,r14,1
  MOVI r4,32
  CMP r3,r4
  JMP[GE] @ninit_hi
  MOVI r4,0
  JMP @ninit_set
ninit_hi:
  MOVI r4,1
ninit_set:
  ST r4,r1,#NC_NODE
  LD r3,r14,1
  ADD r3,r3,r13
  JMP @ninit_loop
ninit_done:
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
  MOVI r3,290
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; push r2=cpu r3=id.
push:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r1,#CTX
  CALL @nsched_push
  MOVI r2,0
  MOVI r3,291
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

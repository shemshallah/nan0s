; nansched_block_test.nas - block-cache key/epoch and F1 trap-frame binding.
;
; Two tasks carry a block key/epoch, a trap-frame base and 16:16 hit/miss
; counters in their scheduler records.  A one-entry per-CPU cache is compared
; on every dispatch; a block runs in two stages so preemption happens
; mid-block and the next dispatch must resume from the saved frame pc.
;
; The gate emits exactly O.  A failure prints one tag and halts.
;
; Guest map (word addresses):
;   0x7000   stack
;   0x7F00   scratch
;   0x20000  scheduler context
;   0x20800  ops table
;   0x21000  task arena (24 words/task)
;   0x22000  trap frames (2 x 8 words)
;   0x22100  one-entry block cache [key, epoch]

.equ CTX       0x20000
.equ OPS       0x20800
.equ ARENA     0x21000
.equ FRAMES    0x22000
.equ CACHE     0x22100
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

; ---- task 0: key 0x11 epoch 1, frame 0, two-stage block
MOVI r2,0
MOVI r3,0
MOVI r4,1
MOVI r5,100
MOVI r6,0
CALL @task
LA r1,#CTX
MOVI r2,0
MOVI r3,0x11
MOVI r4,1
CALL @nsched_block
MOVI r2,0
MOVI r3,210
CALL @chk
LA r1,#CTX
MOVI r2,0
LA r3,#FRAMES
CALL @nsched_frame
MOVI r2,0
MOVI r3,211
CALL @chk
LA r4,#FRAMES
MOVI r5,0x10
ST r5,r4,0
MOVI r5,0x100
ST r5,r4,1

; ---- task 1: key 0x22 epoch 1, frame 1
MOVI r2,1
MOVI r3,0
MOVI r4,1
MOVI r5,100
MOVI r6,0
CALL @task
LA r1,#CTX
MOVI r2,1
MOVI r3,0x22
MOVI r4,1
CALL @nsched_block
MOVI r2,0
MOVI r3,212
CALL @chk
LA r1,#CTX
MOVI r2,1
LA r3,0x22008
CALL @nsched_frame
MOVI r2,0
MOVI r3,213
CALL @chk
LA r4,#FRAMES
MOVI r5,0x30
ST r5,r4,8
MOVI r5,0x100
ST r5,r4,9

; ---- push A then B, cache starts empty
MOVI r2,0
MOVI r3,0
CALL @push
LA r3,#CACHE
ST r0,r3,0
ST r0,r3,1

; ---- A dispatch 1: miss, frame 0x10 -> 0x20, pc 0x100 -> 0x104
LA r1,#CTX
MOVI r2,0
CALL @nsched_pop
MOVI r2,0
MOVI r3,214
CALL @chk
MOVI r2,0
CALL @dispatch
LA r3,#FRAMES
LD r1,r3,0
MOVI r2,0x20
MOVI r3,215
CALL @chk
LA r3,#FRAMES
LD r1,r3,1
MOVI r2,0x104
MOVI r3,216
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_preempt
MOVI r2,0
MOVI r3,217
CALL @chk

; ---- A dispatch 2: cache hit, resume pc 0x104 -> 0x100, 0x20 -> 0x21
LA r1,#CTX
MOVI r2,0
CALL @nsched_pop
MOVI r2,0
MOVI r3,218
CALL @chk
MOVI r2,0
CALL @dispatch
LA r3,#FRAMES
LD r1,r3,0
MOVI r2,0x21
MOVI r3,219
CALL @chk
LA r3,#FRAMES
LD r1,r3,1
MOVI r2,0x100
MOVI r3,220
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_preempt
MOVI r2,0
MOVI r3,221
CALL @chk

; ---- bump A's block epoch: next dispatch must miss
LA r1,#CTX
MOVI r2,0
MOVI r3,0x11
MOVI r4,2
CALL @nsched_block
MOVI r2,0
MOVI r3,222
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_pop
MOVI r2,0
MOVI r3,223
CALL @chk
MOVI r2,0
CALL @dispatch
LA r3,#FRAMES
LD r1,r3,0
MOVI r2,0x31
MOVI r3,224
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_preempt
MOVI r2,0
MOVI r3,225
CALL @chk

; ---- B joins the queue behind A
MOVI r2,0
MOVI r3,1
CALL @push

; ---- A again (hit), then B (miss), then A (miss after B)
LA r1,#CTX
MOVI r2,0
CALL @nsched_pop
MOVI r2,0
MOVI r3,226
CALL @chk
MOVI r2,0
CALL @dispatch
LA r3,#FRAMES
LD r1,r3,0
MOVI r2,0x32
MOVI r3,227
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_preempt
MOVI r2,0
MOVI r3,228
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_pop
MOVI r2,1
MOVI r3,229
CALL @chk
MOVI r2,1
CALL @dispatch
LA r3,#FRAMES
LD r1,r3,8
MOVI r2,0x40
MOVI r3,230
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_preempt
MOVI r2,1
MOVI r3,231
CALL @chk
LA r1,#CTX
MOVI r2,0
CALL @nsched_pop
MOVI r2,0
MOVI r3,232
CALL @chk
MOVI r2,0
CALL @dispatch
LA r3,#FRAMES
LD r1,r3,0
MOVI r2,0x42
MOVI r3,233
CALL @chk
LA r3,#FRAMES
LD r1,r3,1
MOVI r2,0x104
MOVI r3,234
CALL @chk

; ---- exact counters: A 2 hits / 3 misses, B 0 hits / 1 miss
LA r1,#CTX
MOVI r2,0
LA r3,#TMP
CALL @nsched_block_get
MOVI r2,0
MOVI r3,235
CALL @chk
LA r3,#TMP
LD r1,r3,3
LA r2,0x20003
MOVI r3,236
CALL @chk
LA r1,#CTX
MOVI r2,1
LA r3,#TMP
CALL @nsched_block_get
MOVI r2,0
MOVI r3,237
CALL @chk
LA r3,#TMP
LD r1,r3,3
MOVI r2,1
MOVI r3,238
CALL @chk
; key/epoch/frame metadata
LA r3,#TMP
LD r1,r3,0
MOVI r2,0x22
MOVI r3,239
CALL @chk
LA r3,#TMP
LD r1,r3,2
LA r2,#FRAMES+8
MOVI r3,240
CALL @chk

; ---- argument validation
LA r1,#CTX
MOVI r2,4
MOVI r3,1
MOVI r4,1
CALL @nsched_block
MOVI r2,3
MOVI r3,241
CALL @chk
LA r1,#CTX
MOVI r2,4
LA r3,#FRAMES
CALL @nsched_frame
MOVI r2,3
MOVI r3,242
CALL @chk
LA r1,#CTX
MOVI r2,0
MOVI r3,2
CALL @nsched_block_result
MOVI r2,3
MOVI r3,243
CALL @chk
LA r1,#CTX
MOVI r2,4
LA r3,#TMP
CALL @nsched_block_get
MOVI r2,3
MOVI r3,244
CALL @chk

MOVI r1,79
PUTC r1
HALT

; ---------------------------------------------------------------------------
; dispatch r2=id.  One cache lookup + one block stage.
dispatch:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r2,r14,8
  LA r1,#CTX
  LD r2,r14,8
  LA r3,#TMP
  CALL @nsched_block_get
  MOVI r2,0
  MOVI r3,245
  CALL @chk

  ; cache hit if key and epoch both match
  LA r4,#CACHE
  LD r5,r4,0
  LA r3,#TMP
  LD r6,r3,0
  CMP r5,r6
  JMP[NE] @d_miss
  LD r5,r4,1
  LD r6,r3,1
  CMP r5,r6
  JMP[NE] @d_miss
  MOVI r5,1
  JMP @d_hit
d_miss:
  MOVI r5,0
d_hit:
  ST r5,r14,9
  LA r3,#TMP
  LD r6,r3,0
  ST r6,r4,0
  LD r6,r3,1
  ST r6,r4,1
  LA r1,#CTX
  LD r2,r14,8
  LD r3,r14,9
  CALL @nsched_block_result
  MOVI r2,0
  MOVI r3,246
  CALL @chk

  ; run one stage of the block from the saved trap frame
  LA r3,#TMP
  LD r4,r3,2
  ST r4,r14,10
  LD r5,r4,0
  LD r6,r4,1
  MOVI r7,0x100
  CMP r6,r7
  JMP[NE] @d_stage2
  ADDI r5,r5,0x10
  MOVI r7,0x104
  ST r7,r4,1
  JMP @d_save
d_stage2:
  ADDI r5,r5,1
  MOVI r7,0x100
  ST r7,r4,1
d_save:
  ST r5,r4,0
  LD r6,r14,1
  LD r7,r14,2
  LD r8,r14,3
  LD r9,r14,4
  LD r10,r14,5
  LD r11,r14,6
  LD r12,r14,7
  ADDI r14,r14,#NSD_FRAME_NEG
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; init_ctx: one logical CPU, 4 tasks x 24 words.
init_ctx:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r1,#CTX
  MOVI r2,1
  LA r3,#ARENA
  MOVI r4,29
  MOVI r5,4
  LA r6,#OPS
  CALL @nsched_init
  MOVI r2,0
  MOVI r3,247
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
  MOVI r3,248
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
  MOVI r3,249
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

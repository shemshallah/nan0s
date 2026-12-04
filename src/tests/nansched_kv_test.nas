; nansched_kv_test.nas - KV/NUMA-aware steal policy.
;
; Exercises the node map, per-task KV slab/bytes/node fields and the
; same-node/deadline-slack-aware victim scan:
;   S1  same-node task with positive slack beats an older other-node head
;   S2  among same-node tasks, positive slack beats an older no-deadline task
;   S3  expired tasks: pass 2 still prefers the same node
;   S4  affinity-ineligible victims are skipped
;   S5  no node map: legacy FIFO head steal is preserved
;   S6  empty victim set: NSD_NONE
;
; The gate emits exactly O.  A failure prints one tag and halts.
;
; Guest map (word addresses):
;   0x7000   stack
;   0x7F00   scratch
;   0x20000  scheduler context
;   0x20800  ops table
;   0x21000  task arena (16 words/task)
;   0x22000  per-CPU node map

.equ CTX       0x20000
.equ OPS       0x20800
.equ ARENA     0x21000
.equ NODEMAP   0x22000
.equ STACK     0x7000
.equ TMP       0x7F00
.equ SCR       0x7F10

.org 0
JMP @main
.include "../lib/nansched_mp.nas"

main:
MOVI r13,1
MOVI r14,#STACK
CALL @sim_ops
CALL @s1
CALL @s2
CALL @s3
CALL @s4
CALL @s5
CALL @s6
MOVI r1,79
PUTC r1
HALT

; ---------------------------------------------------------------------------
; S1: thief CPU1 (node 1) skips the older node-0 head and steals task 1.
s1:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,1
  MOVI r8,0x1000
  MOVI r9,0
  CALL @task
  MOVI r2,1
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,100
  MOVI r7,2
  MOVI r8,0x2000
  MOVI r9,1
  CALL @task
  MOVI r2,0
  MOVI r3,0
  CALL @push
  MOVI r2,0
  MOVI r3,1
  CALL @push

  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,1
  MOVI r3,65
  CALL @chk

  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,66
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_peek
  MOVI r2,0
  MOVI r3,67
  CALL @chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,68
  CALL @chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_current
  MOVI r2,0xFFFF
  MOVI r3,69
  CALL @chk

  LA r1,#CTX
  MOVI r2,1
  LA r3,#TMP
  CALL @nsched_kv_get
  MOVI r2,0
  MOVI r3,70
  CALL @chk
  LA r3,#TMP
  LD r1,r3,0
  MOVI r2,2
  MOVI r3,71
  CALL @chk
  LA r3,#TMP
  LD r1,r3,1
  MOVI r2,0x2000
  MOVI r3,72
  CALL @chk
  LA r3,#TMP
  LD r1,r3,2
  MOVI r2,1
  MOVI r3,73
  CALL @chk

  LA r1,#CTX
  LD r1,r1,#NSD_C_KVSTEALS
  MOVI r2,1
  MOVI r3,74
  CALL @chk
  LA r1,#CTX
  LD r1,r1,#NSD_C_STEALS
  MOVI r2,1
  MOVI r3,75
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S2: both victims on node 1; the positive-slack task beats the older
; no-deadline head.
s2:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,5
  CALL @advance_tick
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,1
  MOVI r7,1
  MOVI r8,0x1000
  MOVI r9,1
  CALL @task
  MOVI r2,1
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,100
  MOVI r7,2
  MOVI r8,0x2000
  MOVI r9,1
  CALL @task
  MOVI r2,0
  MOVI r3,0
  CALL @push
  MOVI r2,0
  MOVI r3,1
  CALL @push

  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,1
  MOVI r3,76
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,77
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_peek
  MOVI r2,0
  MOVI r3,78
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S3: tick past both deadlines.  Pass 1 must reject both expired tasks; pass 2
; still takes the same-node victim, not the older other-node head.
s3:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,5
  CALL @advance_tick
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,1
  MOVI r7,1
  MOVI r8,0x1000
  MOVI r9,0
  CALL @task
  MOVI r2,1
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,1
  MOVI r7,2
  MOVI r8,0x2000
  MOVI r9,1
  CALL @task
  MOVI r2,0
  MOVI r3,0
  CALL @push
  MOVI r2,0
  MOVI r3,1
  CALL @push

  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,1
  MOVI r3,79
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,80
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_peek
  MOVI r2,0
  MOVI r3,81
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S4: the node-matching head is pinned to CPU0; the scan skips it and takes
; the CPU1-eligible task behind it.
s4:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,1
  MOVI r5,10
  MOVI r6,100
  MOVI r7,1
  MOVI r8,0x1000
  MOVI r9,1
  CALL @task
  MOVI r2,1
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,2
  MOVI r8,0x2000
  MOVI r9,1
  CALL @task
  MOVI r2,0
  MOVI r3,0
  CALL @push
  MOVI r2,0
  MOVI r3,1
  CALL @push

  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,1
  MOVI r3,82
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,83
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_peek
  MOVI r2,0
  MOVI r3,84
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S5: clearing the node map must restore the legacy FIFO head steal, even
; though task 1 is on the thief's node and has positive slack.
s5:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_node_map
  MOVI r2,0
  MOVI r3,85
  CALL @chk
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,1
  MOVI r8,0x1000
  MOVI r9,0
  CALL @task
  MOVI r2,1
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,100
  MOVI r7,2
  MOVI r8,0x2000
  MOVI r9,1
  CALL @task
  MOVI r2,0
  MOVI r3,0
  CALL @push
  MOVI r2,0
  MOVI r3,1
  CALL @push

  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,0
  MOVI r3,86
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,87
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_peek
  MOVI r2,1
  MOVI r3,88
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S6: empty victim queues.
s6:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,0xFFFF
  MOVI r3,89
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; init_ctx: 2 CPUs, 16 tasks, node map CPU0=0 CPU1=1.
init_ctx:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r1,#CTX
  MOVI r2,2
  LA r3,#ARENA
  MOVI r4,16
  MOVI r5,16
  LA r6,#OPS
  CALL @nsched_init
  MOVI r2,0
  MOVI r3,90
  CALL @chk
  LA r1,#CTX
  LA r2,#NODEMAP
  CALL @nsched_node_map
  MOVI r2,0
  MOVI r3,91
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,0
  CALL @nsched_cpu_node
  MOVI r2,0
  MOVI r3,92
  CALL @chk
  LA r1,#CTX
  MOVI r2,1
  MOVI r3,1
  CALL @nsched_cpu_node
  MOVI r2,0
  MOVI r3,93
  CALL @chk
  LA r1,#CTX
  MOVI r2,2
  MOVI r3,0
  CALL @nsched_cpu_node
  MOVI r2,3
  MOVI r3,94
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; advance_tick r2=count (CPU0), no current task so each tick only advances.
advance_tick:
  ST r15,r14,0
  ADDI r14,r14,9
  ST r2,r14,1
adv_t_loop:
  LD r2,r14,1
  CMP r2,r0
  JMP[EQ] @adv_t_done
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_tick
  LD r2,r14,1
  SUB r2,r2,r13
  ST r2,r14,1
  JMP @adv_t_loop
adv_t_done:
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; task r2=id r3=home r4=aff r5=budget r6=deadline r7=slab r8=bytes r9=node.
task:
  ST r15,r14,0
  ADDI r14,r14,9
  ST r2,r0,#SCR
  ST r7,r0,#SCR+1
  ST r8,r0,#SCR+2
  ST r9,r0,#SCR+3
  LA r1,#CTX
  CALL @nsched_task_add
  MOVI r2,0
  MOVI r3,95
  CALL @chk
  LA r1,#CTX
  LD r2,r0,#SCR
  LD r3,r0,#SCR+1
  LD r4,r0,#SCR+2
  LD r5,r0,#SCR+3
  CALL @nsched_kv
  MOVI r2,0
  MOVI r3,96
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
  MOVI r3,97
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

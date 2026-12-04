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
;   S7  SLIT order picks the nearest node (tie by lowest id) over the head
;   S8  no task on the nearest node: continue to the next-nearest node
;   S9  deadline slack outranks distance across all nodes
;   S10 expired tasks: pass 2 starts at the nearest node
;   S11 KV migration drains the source, fences the new generation and starts
;       it on the destination only after commit
;   S12 a pending fence blocks a second migration; commit then allows it
;   S13 non-KV migration keeps the immediate enqueue path
;   S14 KV placement fills HBM, then CXL, then PMEM through real nheap tiers
;   S15 a remote PMEM KV task is skipped for a hotter remote task
;   S16 a local PMEM KV task is still stealable
;   S17 only remote PMEM tasks: the steal returns NSD_NONE
;   S18 a hot victim's non-urgent queued task is not stolen
;   S19 the deadline-urgent override steals it despite the hot victim
;   S20 after the victim consumes its hysteresis ticks, the steal succeeds
;   S21 live-generation handoff carries the trace head through KV migration
;       and the destination epoch fence; the old generation drains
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
;   0x22500  4x4 SLIT distance matrix

.equ CTX       0x20000
.equ OPS       0x20800
.equ ARENA     0x21000
.equ NODEMAP   0x22000
.equ DIST      0x22500
.equ HCTX0     0x23000
.equ HCTX1     0x23010
.equ HCTX2     0x23020
.equ HDESC0    0x23100
.equ HDESC1    0x23200
.equ HDESC2    0x23300
.equ HLIST0    0x23400
.equ HLIST1    0x23410
.equ HLIST2    0x23420
.equ HEAPS     0x23510
.equ STACK     0x7000
.equ TMP       0x7F00
.equ SCR       0x7F10

.org 0
JMP @main
.include "../lib/nansched_mp.nas"
.include "../lib/nheap.nas"
.include "../lib/nansched_kv.nas"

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
CALL @s7
CALL @s8
CALL @s9
CALL @s10
CALL @s11
CALL @s12
CALL @s13
CALL @s14
CALL @s15
CALL @s16
CALL @s17
CALL @s18
CALL @s19
CALL @s20
CALL @s21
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
; S7: local node empty.  SLIT says node 2 and 3 are 11 away, node 0 is 20;
; the tie goes to node 2, so the third task is stolen before the head.
s7:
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
  MOVI r6,0
  MOVI r7,2
  MOVI r8,0x2000
  MOVI r9,3
  CALL @task
  MOVI r2,2
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,3
  MOVI r8,0x3000
  MOVI r9,2
  CALL @task
  MOVI r2,0
  MOVI r3,0
  CALL @push
  MOVI r2,0
  MOVI r3,1
  CALL @push
  MOVI r2,0
  MOVI r3,2
  CALL @push

  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,2
  MOVI r3,104
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,2
  MOVI r3,105
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_peek
  MOVI r2,0
  MOVI r3,106
  CALL @chk
  LA r1,#CTX
  LD r1,r1,#NSD_C_KVSTEALS
  MOVI r2,1
  MOVI r3,107
  CALL @chk
  LA r1,#CTX
  LD r1,r1,#NSD_C_STEALS
  MOVI r2,1
  MOVI r3,108
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S8: node 2 has no task; the scan continues to node 3 (11) before node 0 (20).
s8:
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
  MOVI r6,0
  MOVI r7,2
  MOVI r8,0x2000
  MOVI r9,3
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
  MOVI r3,110
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,111
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_peek
  MOVI r2,0
  MOVI r3,112
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S9: a live far task must be taken in pass 1 before an expired near task in
; pass 2 (slack outranks distance).
s9:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,5
  CALL @advance_tick
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,100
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
  MOVI r9,2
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
  MOVI r3,115
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,116
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_peek
  MOVI r2,1
  MOVI r3,117
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S10: both tasks are expired; pass 2 still starts at the nearest node.
s10:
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
  MOVI r9,2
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
  MOVI r3,120
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,121
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_peek
  MOVI r2,0
  MOVI r3,122
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S11: KV migration drains CPU0, fences the new generation, and commit starts
; the task on CPU1 with the slab retargeted to node 1.
s11:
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
  MOVI r2,0
  MOVI r3,0
  CALL @push

  MOVI r2,0
  MOVI r3,0
  MOVI r4,1
  MOVI r5,0
  MOVI r6,130
  CALL @migrate_chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,0
  MOVI r3,131
  CALL @chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_qlen
  MOVI r2,0
  MOVI r3,132
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_current
  MOVI r2,0xFFFF
  MOVI r3,133
  CALL @chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_current
  MOVI r2,0xFFFF
  MOVI r3,134
  CALL @chk

  MOVI r2,0
  MOVI r3,1
  MOVI r4,5
  MOVI r5,135
  CALL @kr_chk
  MOVI r2,0
  MOVI r3,2
  MOVI r4,5
  MOVI r5,136
  CALL @kr_chk
  MOVI r2,0
  MOVI r3,1
  MOVI r4,5
  MOVI r5,137
  CALL @kc_chk
  MOVI r2,0
  MOVI r3,2
  MOVI r4,0
  MOVI r5,138
  CALL @kc_chk

  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,139
  CALL @chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_peek
  MOVI r2,0
  MOVI r3,140
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,0
  MOVI r3,141
  CALL @chk

  MOVI r2,0
  MOVI r3,1
  MOVI r4,5
  MOVI r5,142
  CALL @kr_chk
  MOVI r2,0
  MOVI r3,2
  MOVI r4,0
  MOVI r5,143
  CALL @kr_chk
  LA r3,#TMP
  LD r1,r3,0
  MOVI r2,1
  MOVI r3,144
  CALL @chk
  LA r3,#TMP
  LD r1,r3,1
  MOVI r2,0x1000
  MOVI r3,145
  CALL @chk
  LA r3,#TMP
  LD r1,r3,2
  MOVI r2,1
  MOVI r3,146
  CALL @chk
  MOVI r2,0
  MOVI r3,2
  MOVI r4,0
  MOVI r5,147
  CALL @kc_chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,148
  CALL @chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_pop
  MOVI r2,0
  MOVI r3,149
  CALL @chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_qlen
  MOVI r2,0
  MOVI r3,150
  CALL @chk
  LA r1,#CTX
  LD r1,r1,#NSD_C_KVMIGS
  MOVI r2,1
  MOVI r3,151
  CALL @chk
  LA r1,#CTX
  LD r1,r1,#NSD_C_MIGS
  MOVI r2,1
  MOVI r3,152
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S12: an uncommitted generation blocks remigration; commit unblocks it.
s12:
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
  MOVI r2,0
  MOVI r3,0
  CALL @push

  MOVI r2,0
  MOVI r3,0
  MOVI r4,1
  MOVI r5,0
  MOVI r6,160
  CALL @migrate_chk
  MOVI r2,0
  MOVI r3,1
  MOVI r4,0
  MOVI r5,2
  MOVI r6,161
  CALL @migrate_chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_qlen
  MOVI r2,0
  MOVI r3,162
  CALL @chk
  MOVI r2,0
  MOVI r3,2
  MOVI r4,0
  MOVI r5,163
  CALL @kc_chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,164
  CALL @chk

  MOVI r2,0
  MOVI r3,1
  MOVI r4,0
  MOVI r5,0
  MOVI r6,165
  CALL @migrate_chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_qlen
  MOVI r2,0
  MOVI r3,166
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,0
  MOVI r3,167
  CALL @chk
  MOVI r2,0
  MOVI r3,2
  MOVI r4,5
  MOVI r5,168
  CALL @kr_chk
  MOVI r2,0
  MOVI r3,3
  MOVI r4,5
  MOVI r5,169
  CALL @kr_chk
  MOVI r2,0
  MOVI r3,3
  MOVI r4,0
  MOVI r5,170
  CALL @kc_chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,171
  CALL @chk
  MOVI r2,0
  MOVI r3,3
  MOVI r4,0
  MOVI r5,172
  CALL @kr_chk
  LA r3,#TMP
  LD r1,r3,2
  MOVI r2,0
  MOVI r3,173
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S13: a task without KV bytes keeps the immediate enqueue on migrate.
s13:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,0
  MOVI r8,0
  MOVI r9,0
  CALL @task
  MOVI r2,0
  MOVI r3,0
  CALL @push
  MOVI r2,0
  MOVI r3,0
  MOVI r4,1
  MOVI r5,0
  MOVI r6,180
  CALL @migrate_chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,181
  CALL @chk
  LA r1,#CTX
  LD r1,r1,#NSD_C_KVMIGS
  MOVI r2,0
  MOVI r3,182
  CALL @chk
  MOVI r2,0
  MOVI r3,1
  MOVI r4,0
  MOVI r5,183
  CALL @kr_chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S14: real nheap tiers.  One 4 KiB page each in HBM/CXL/PMEM; placements of
; task 0/1/2 must land in tier 0/1/2 and task 3 must fail when all are full.
s14:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  CALL @heaps_init
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,0
  MOVI r8,0
  MOVI r9,0
  CALL @task
  MOVI r2,1
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,0
  MOVI r8,0
  MOVI r9,0
  CALL @task
  MOVI r2,2
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,0
  MOVI r8,0
  MOVI r9,0
  CALL @task
  MOVI r2,3
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,0
  MOVI r8,0
  MOVI r9,0
  CALL @task

  LA r1,#CTX
  MOVI r2,0
  MOVI r3,0x1000
  MOVI r4,0
  LA r5,#HEAPS
  CALL @nkv_place
  MOVI r2,0
  MOVI r3,190
  CALL @chk
  LA r5,#ARENA
  LD r1,r5,19
  MOVI r2,0
  MOVI r3,191
  CALL @chk

  LA r1,#CTX
  MOVI r2,1
  MOVI r3,0x1000
  MOVI r4,0
  LA r5,#HEAPS
  CALL @nkv_place
  MOVI r2,0
  MOVI r3,192
  CALL @chk
  LA r5,#ARENA
  LD r1,r5,48
  MOVI r2,1
  MOVI r3,193
  CALL @chk

  LA r1,#CTX
  MOVI r2,2
  MOVI r3,0x1000
  MOVI r4,0
  LA r5,#HEAPS
  CALL @nkv_place
  MOVI r2,0
  MOVI r3,194
  CALL @chk
  LA r5,#ARENA
  LD r1,r5,77
  MOVI r2,2
  MOVI r3,195
  CALL @chk
  LA r1,#CTX
  MOVI r2,2
  LA r3,#TMP
  CALL @nsched_kv_get
  MOVI r2,0
  MOVI r3,196
  CALL @chk
  LA r3,#TMP
  LD r1,r3,0
  LA r2,0x300000
  MOVI r3,197
  CALL @chk

  LA r1,#CTX
  MOVI r2,3
  MOVI r3,0x1000
  MOVI r4,0
  LA r5,#HEAPS
  CALL @nkv_place
  LA r2,0xFFFFFFFF
  MOVI r3,198
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S15: the remote PMEM head is skipped; the hotter remote task behind it is
; stolen instead.
s15:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,100
  MOVI r7,5
  MOVI r8,0x1000
  MOVI r9,0
  CALL @task
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,2
  CALL @nsched_kv_tier
  MOVI r2,0
  MOVI r3,200
  CALL @chk
  MOVI r2,1
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,100
  MOVI r7,6
  MOVI r8,0x1000
  MOVI r9,0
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
  MOVI r3,201
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,202
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S16: a PMEM slab on the thief's own node is local and stealable.
s16:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,100
  MOVI r7,7
  MOVI r8,0x1000
  MOVI r9,1
  CALL @task
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,2
  CALL @nsched_kv_tier
  MOVI r2,0
  MOVI r3,203
  CALL @chk
  MOVI r2,0
  MOVI r3,0
  CALL @push
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,0
  MOVI r3,204
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S17: only a remote PMEM task exists, so nothing is stolen.
s17:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,100
  MOVI r7,8
  MOVI r8,0x1000
  MOVI r9,0
  CALL @task
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,2
  CALL @nsched_kv_tier
  MOVI r2,0
  MOVI r3,205
  CALL @chk
  MOVI r2,0
  MOVI r3,0
  CALL @push
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,0xFFFF
  MOVI r3,206
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,207
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S18: CPU0 runs task 0 with a full budget (consumed 0 ticks), and task 1 is
; queued behind it.  The thief sees a hot victim and skips the non-urgent task.
s18:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,0
  MOVI r8,0
  MOVI r9,0
  CALL @task
  MOVI r2,1
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,0
  MOVI r8,0
  MOVI r9,0
  CALL @task
  MOVI r2,0
  MOVI r3,0
  CALL @push
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_pop
  MOVI r2,0
  MOVI r3,250
  CALL @chk
  MOVI r2,0
  MOVI r3,1
  CALL @push
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,0xFFFF
  MOVI r3,251
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,252
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_current
  MOVI r2,0
  MOVI r3,253
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S19: same hot victim, but the queued task has a near deadline, so the
; urgency override lets the steal proceed.
s19:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,0
  MOVI r8,0
  MOVI r9,0
  CALL @task
  MOVI r2,1
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,1
  MOVI r7,0
  MOVI r8,0
  MOVI r9,0
  CALL @task
  MOVI r2,0
  MOVI r3,0
  CALL @push
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_pop
  MOVI r2,0
  MOVI r3,254
  CALL @chk
  MOVI r2,0
  MOVI r3,1
  CALL @push
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,1
  MOVI r3,255
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,0
  MOVI r3,256
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S20: two ticks consume the hysteresis window; the same non-urgent task is
; now stealable.
s20:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,0
  MOVI r8,0
  MOVI r9,0
  CALL @task
  MOVI r2,1
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,0
  MOVI r8,0
  MOVI r9,0
  CALL @task
  MOVI r2,0
  MOVI r3,0
  CALL @push
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_pop
  MOVI r2,0
  MOVI r3,257
  CALL @chk
  MOVI r2,2
  CALL @advance_tick
  MOVI r2,0
  MOVI r3,1
  CALL @push
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_steal
  MOVI r2,1
  MOVI r3,258
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,0
  MOVI r3,259
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; S21: task 0 has KV + a live trace head.  Migration drains CPU0, bumps the
; task and KV epochs, preserves the trace head and parks the task until the
; destination commits the KV epoch.
s21:
  ST r15,r14,0
  ADDI r14,r14,9
  CALL @init_ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,10
  MOVI r6,0
  MOVI r7,3
  MOVI r8,0x1000
  MOVI r9,0
  CALL @task
  LA r1,#CTX
  MOVI r2,0
  LA r3,0xABCD
  CALL @nsched_trace
  MOVI r2,0
  MOVI r3,350
  CALL @chk
  MOVI r2,0
  MOVI r3,0
  CALL @push

  MOVI r2,0
  MOVI r3,0
  MOVI r4,1
  MOVI r5,0
  MOVI r6,351
  CALL @migrate_chk
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_qlen
  MOVI r2,0
  MOVI r3,352
  CALL @chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_qlen
  MOVI r2,0
  MOVI r3,353
  CALL @chk

  LA r1,#CTX
  MOVI r2,0
  LA r3,#TMP
  CALL @nsched_trace_get
  MOVI r2,0
  MOVI r3,354
  CALL @chk
  LA r3,#TMP
  LD r1,r3,0
  LA r2,0xABCD
  MOVI r3,355
  CALL @chk
  LA r5,#ARENA
  LD r1,r5,10
  MOVI r2,1
  MOVI r3,356
  CALL @chk

  MOVI r2,0
  MOVI r3,1
  MOVI r4,5
  MOVI r5,357
  CALL @kr_chk
  MOVI r2,0
  MOVI r3,2
  MOVI r4,0
  MOVI r5,358
  CALL @kc_chk
  LA r1,#CTX
  MOVI r2,1
  CALL @nsched_qlen
  MOVI r2,1
  MOVI r3,359
  CALL @chk
  LA r1,#CTX
  MOVI r2,0
  LA r3,#TMP
  CALL @nsched_trace_get
  MOVI r2,0
  MOVI r3,360
  CALL @chk
  LA r3,#TMP
  LD r1,r3,0
  LA r2,0xABCD
  MOVI r3,361
  CALL @chk
  MOVI r2,0
  MOVI r3,2
  MOVI r4,0
  MOVI r5,362
  CALL @kr_chk
  LA r3,#TMP
  LD r1,r3,2
  MOVI r2,1
  MOVI r3,363
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; heaps_init: one 4 KiB page in each of HBM (0x100000), CXL (0x200000) and
; PMEM (0x300000), with the three context pointers at HEAPS.
heaps_init:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r1,#HCTX0
  LA r2,#HDESC0
  MOVI r3,8
  LA r4,#HLIST0
  MOVI r5,3
  MOVI r6,1
  CALL @nheap_init
  MOVI r2,0
  MOVI r3,184
  CALL @chk
  LA r1,#HCTX0
  MOVI r2,0
  MOVI r3,0
  LA r4,0x100000
  MOVI r5,0
  MOVI r6,1
  MOVI r7,0
  CALL @nheap_add
  MOVI r2,0
  MOVI r3,185
  CALL @chk

  LA r1,#HCTX1
  LA r2,#HDESC1
  MOVI r3,8
  LA r4,#HLIST1
  MOVI r5,3
  MOVI r6,1
  CALL @nheap_init
  MOVI r2,0
  MOVI r3,186
  CALL @chk
  LA r1,#HCTX1
  MOVI r2,0
  MOVI r3,0
  LA r4,0x200000
  MOVI r5,0
  MOVI r6,1
  MOVI r7,0
  CALL @nheap_add
  MOVI r2,0
  MOVI r3,187
  CALL @chk

  LA r1,#HCTX2
  LA r2,#HDESC2
  MOVI r3,8
  LA r4,#HLIST2
  MOVI r5,3
  MOVI r6,1
  CALL @nheap_init
  MOVI r2,0
  MOVI r3,188
  CALL @chk
  LA r1,#HCTX2
  MOVI r2,0
  MOVI r3,0
  LA r4,0x300000
  MOVI r5,0
  MOVI r6,1
  MOVI r7,0
  CALL @nheap_add
  MOVI r2,0
  MOVI r3,189
  CALL @chk

  LA r5,#HEAPS
  LA r6,#HCTX0
  ST r6,r5,0
  LA r6,#HCTX1
  ST r6,r5,1
  LA r6,#HCTX2
  ST r6,r5,2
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
  MOVI r4,29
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

  ; distance API validation: non-null matrix required when count > 0
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,4
  CALL @nsched_node_dist
  MOVI r2,3
  MOVI r3,101
  CALL @chk
  ; clear is valid, then install the real 4x4 SLIT matrix
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,0
  CALL @nsched_node_dist
  MOVI r2,0
  MOVI r3,102
  CALL @chk
  LA r4,#DIST
  MOVI r5,10
  ST r5,r4,0
  MOVI r5,20
  ST r5,r4,1
  MOVI r5,12
  ST r5,r4,2
  MOVI r5,12
  ST r5,r4,3
  MOVI r5,20
  ST r5,r4,4
  MOVI r5,10
  ST r5,r4,5
  MOVI r5,11
  ST r5,r4,6
  MOVI r5,11
  ST r5,r4,7
  MOVI r5,12
  ST r5,r4,8
  MOVI r5,11
  ST r5,r4,9
  MOVI r5,10
  ST r5,r4,10
  MOVI r5,22
  ST r5,r4,11
  MOVI r5,12
  ST r5,r4,12
  MOVI r5,11
  ST r5,r4,13
  MOVI r5,22
  ST r5,r4,14
  MOVI r5,10
  ST r5,r4,15
  LA r1,#CTX
  LA r2,#DIST
  MOVI r3,4
  CALL @nsched_node_dist
  MOVI r2,0
  MOVI r3,103
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; migrate_chk r2=id r3=from r4=to r5=expected r6=tag.
migrate_chk:
  ST r15,r14,0
  ADDI r14,r14,9
  ST r2,r14,1
  ST r3,r14,2
  ST r4,r14,3
  ST r5,r14,4
  ST r6,r14,5
  LA r1,#CTX
  LD r2,r14,1
  LD r3,r14,2
  LD r4,r14,3
  CALL @nsched_migrate
  LD r2,r14,4
  LD r3,r14,5
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; kr_chk r2=id r3=epoch r4=expected code r5=tag.
kr_chk:
  ST r15,r14,0
  ADDI r14,r14,9
  ST r2,r14,1
  ST r3,r14,2
  ST r4,r14,3
  ST r5,r14,4
  LA r1,#CTX
  LD r2,r14,1
  LD r3,r14,2
  LA r4,#TMP
  CALL @nsched_kv_read
  LD r2,r14,3
  LD r3,r14,4
  CALL @chk
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; kc_chk r2=id r3=epoch r4=expected code r5=tag.
kc_chk:
  ST r15,r14,0
  ADDI r14,r14,9
  ST r2,r14,1
  ST r3,r14,2
  ST r4,r14,3
  ST r5,r14,4
  LA r1,#CTX
  LD r2,r14,1
  LD r3,r14,2
  CALL @nsched_kv_commit
  LD r2,r14,3
  LD r3,r14,4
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

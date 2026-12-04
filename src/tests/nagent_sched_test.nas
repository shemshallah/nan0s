; nagent_sched_test.nas - nagent <-> nansched 2-CPU binding handoff.
;
; Binds agent 1 to task 0, checks cpu/node/slot/frame/trace/budget/deadline,
; appends trace events, runs the task on CPU0, migrates both to CPU1,
; checkpoints and restores, and verifies the record fields survive.
.org 0
JMP @main
.include "../lib/nansmp.nas"
.include "../lib/nansched_mp.nas"
.include "../lib/nagent.nas"
.include "../lib/nagent_sched.nas"

.equ CTX   0x20000
.equ OPS   0x20800
.equ ARENA 0x21000
.equ NMAP  0x22000
.equ STORE 0x24000
.equ STACK 0x7000
.equ TMP   0x7F00

main:
  MOVI r13,1
  MOVI r14,#STACK
  CALL @sim_ops
  LA r1,#CTX
  MOVI r2,2
  LA r3,#ARENA
  MOVI r4,29
  MOVI r5,2
  LA r6,#OPS
  CALL @nsched_init
  CMP r1,r0
  JMP[NE] @fail
  LA r1,#CTX
  LA r2,#NMAP
  CALL @nsched_node_map
  CMP r1,r0
  JMP[NE] @fail
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,0
  CALL @nsched_cpu_node
  LA r1,#CTX
  MOVI r2,1
  MOVI r3,1
  CALL @nsched_cpu_node
  CALL @nagent_init

  MOVI r1,0
  MOVI r2,0
  MOVI r3,0
  CALL @nagent_create
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail

  LA r1,#CTX
  MOVI r2,0
  MOVI r3,0
  MOVI r4,3
  MOVI r5,120
  MOVI r6,7
  CALL @nsched_task_add
  CMP r1,r0
  JMP[NE] @fail

  MOVI r1,1
  LA r2,#CTX
  MOVI r3,0
  CALL @nagent_task_bind
  CMP r1,r0
  JMP[NE] @fail

  MOVI r1,1
  CALL @nagent_record
  ADD r10,r1,r0
  CMP r10,r0
  JMP[EQ] @fail
  LA r11,#ARENA
  ; agent cpu/node/slot
  LD r1,r10,5
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r10,6
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r10,7
  CMP r1,r0
  JMP[NE] @fail
  ; frame pointer and budget/deadline
  ADDI r2,r10,24
  LD r1,r10,8
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r11,22
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r11,4
  MOVI r2,120
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r11,5
  MOVI r2,7
  CMP r1,r2
  JMP[NE] @fail

  ; trace events, then sync into the task
  MOVI r1,1
  MOVI r2,1
  MOVI r3,0xAA
  MOVI r4,0xBB
  CALL @nagent_trace_append
  CMP r1,r0
  JMP[EQ] @fail
  MOVI r1,1
  MOVI r2,2
  MOVI r3,0xCC
  MOVI r4,0xDD
  CALL @nagent_trace_append
  MOVI r1,1
  LA r2,#CTX
  MOVI r3,0
  CALL @nagent_task_sync
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,1
  CALL @nagent_record
  ADD r10,r1,r0
  LD r2,r10,14
  LA r11,#ARENA
  LD r1,r11,28
  CMP r1,r2
  JMP[NE] @fail

  ; the task frame points into the agent record
  MOVI r2,0x1234
  ST r2,r10,24
  LD r1,r11,22
  LD r1,r1,0
  MOVI r2,0x1234
  CMP r1,r2
  JMP[NE] @fail

  ; run on CPU0
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,0
  CALL @nsched_push
  CMP r1,r0
  JMP[NE] @fail
  LA r1,#CTX
  MOVI r2,0
  CALL @nsched_pop
  CMP r1,r0
  JMP[NE] @fail

  ; migrate agent and task to CPU1
  MOVI r1,1
  MOVI r2,1
  MOVI r3,1
  MOVI r4,1
  MOVI r5,1
  CALL @nagent_migrate
  CMP r1,r0
  JMP[NE] @fail
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,0
  MOVI r4,1
  CALL @nsched_migrate
  CMP r1,r0
  JMP[NE] @fail
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,0
  MOVI r4,0
  MOVI r5,1
  CALL @nsched_kv
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,1
  LA r2,#CTX
  MOVI r3,0
  CALL @nagent_task_sync
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,1
  CALL @nagent_record
  ADD r10,r1,r0
  LD r1,r10,5
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r10,6
  CMP r1,r2
  JMP[NE] @fail

  ; checkpoint + restore preserves the bound fields
  MOVI r1,1
  LA r2,#STORE
  MOVI r3,128
  CALL @nagent_checkpoint
  CMP r1,r0
  JMP[EQ] @fail
  LA r1,#STORE
  MOVI r2,128
  CALL @nagent_restore
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,1
  CALL @nagent_record
  ADD r10,r1,r0
  LD r1,r10,5
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r10,6
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r10,7
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r10,24
  MOVI r2,0x1234
  CMP r1,r2
  JMP[NE] @fail

  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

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

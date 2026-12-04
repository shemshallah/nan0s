; nagent_sched.nas - bind nagent records to nansched_mp task records.
;
; Link after nagent.nas and nansched_mp.nas.  The agent record owns the
; scheduler slot, cpu/node, 24-word trap-frame base and trace head; the task
; record points at the same frame and carries the trace head for scheduling.
;
; API:
;   nagent_task_bind r1=id r2=ctx r3=task -> 0/2/3
;   nagent_task_sync r1=id r2=ctx r3=task -> 0/2/3

.equ NTS_T_CPU      1
.equ NTS_T_BUDGET   4
.equ NTS_T_DEADLINE 5
.equ NTS_T_KVNODE   15
.equ NTS_T_FRAME    22
.equ NTS_T_TRACE    28
.equ NTS_C_ARENA    1
.equ NTS_C_STRIDE   2
.equ NTS_C_CAP      3

; r1=ctx r2=task -> r1=task record or 0
nts_rec:
  CMP r1,r0
  JMP[EQ] @nts_rec_bad
  LD r3,r1,#NTS_C_CAP
  CMP r2,r3
  JMP[GE] @nts_rec_bad
  LD r3,r1,#NTS_C_ARENA
  LD r4,r1,#NTS_C_STRIDE
  MUL r2,r2,r4
  ADD r1,r3,r2
  RET
nts_rec_bad:
  MOVI r1,0
  RET

; nagent_task_bind r1=id r2=ctx r3=task -> 0/2/3
nagent_task_bind:
  ST r15,r14,0
  ADDI r14,r14,12
  ST r1,r14,1
  ST r2,r14,2
  ST r3,r14,3
  CALL @nagent_record
  CMP r1,r0
  JMP[EQ] @nts_bind_bad
  ST r1,r14,4
  LD r1,r14,2
  LD r2,r14,3
  CALL @nts_rec
  CMP r1,r0
  JMP[EQ] @nts_bind_bad
  ST r1,r14,5
  LD r3,r14,4
  LD r2,r1,#NTS_T_CPU
  ST r2,r3,#NAG_CPU_F
  LD r2,r1,#NTS_T_KVNODE
  ST r2,r3,#NAG_NODE_F
  LD r2,r14,3
  ST r2,r3,#NAG_SLOT_F
  LD r2,r3,#NAG_FRAME_F
  ST r2,r1,#NTS_T_FRAME
  LD r2,r3,#NAG_TRACE_F
  ST r2,r1,#NTS_T_TRACE
  LD r1,r14,4
  CALL @nag_seal
  MOVI r1,0
  JMP @nts_bind_out
nts_bind_bad:
  MOVI r1,#NAG_EBAD
nts_bind_out:
  ADDI r14,r14,-12
  LD r15,r14,0
  RET

; nagent_task_sync r1=id r2=ctx r3=task -> 0/2/3
nagent_task_sync:
  ST r15,r14,0
  ADDI r14,r14,12
  ST r1,r14,1
  ST r2,r14,2
  ST r3,r14,3
  CALL @nagent_record
  CMP r1,r0
  JMP[EQ] @nts_sync_bad
  ST r1,r14,4
  LD r1,r14,2
  LD r2,r14,3
  CALL @nts_rec
  CMP r1,r0
  JMP[EQ] @nts_sync_bad
  ST r1,r14,5
  LD r3,r14,4
  LD r2,r1,#NTS_T_CPU
  ST r2,r3,#NAG_CPU_F
  LD r2,r1,#NTS_T_KVNODE
  ST r2,r3,#NAG_NODE_F
  LD r2,r14,3
  ST r2,r3,#NAG_SLOT_F
  LD r2,r1,#NTS_T_TRACE
  ST r2,r3,#NAG_TRACE_F
  LD r2,r1,#NTS_T_BUDGET
  ST r2,r3,#NAG_BUDGET_F
  LD r2,r1,#NTS_T_DEADLINE
  ST r2,r3,#NAG_DEADLINE_F
  LD r1,r14,4
  CALL @nag_seal
  MOVI r1,0
  JMP @nts_sync_out
nts_sync_bad:
  MOVI r1,#NAG_EBAD
nts_sync_out:
  ADDI r14,r14,-12
  LD r15,r14,0
  RET

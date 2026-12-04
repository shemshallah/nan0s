; nansched_ap_test.nas - real nsched_* policy on each F1 AP.
;
; Each physical CPU runs this same flat image.  It selects a private scheduler
; context/arena/frames and a private NanCore record range (via ctx[17]), adds
; two tasks, and rotates them with pop/tick/preempt.  Each task has a saved
; frame word; the count must resume across switches.  Results are written per
; physical CPU at 0x8000 + cpu*16 for the S1 C transcript.
;
; Word map:
;   0x2000 + cpu*0x2000  context (header + stats)
;   +0x800               ops table
;   +0x1000              arena (4 x 28 words)
;   +0x1800              task frames (2 x 16 words)
;   0xF000 + cpu*0x80    NanCore record (64 words; ctx[17])
;   0x8000 + cpu*16      result [a,b,switches,last,qlen,current]
;   0x7F00..0x7F03       per-run scratch

.equ CTX_BASE   0x2000
.equ CTX_STRIDE 0x2000
.equ OPS_OFF    0x800
.equ ARENA_OFF  0x1000
.equ FRAME_OFF  0x1800
.equ NC_BASE    0xF000
.equ NC_STRIDE  0x80
.equ RES_BASE   0x8000
.equ CPUVAR     0x7F00
.equ CTXVAR     0x7F01
.equ LASTVAR    0x7F02
.equ RESVAR     0x7F03
.equ STACK      0x7000

.org 0
JMP @main
.include "../lib/nansmp.nas"
.include "../lib/nansched_mp.nas"
.include "../lib/nansched_nansmp.nas"

main:
  MOVI r13,1
  CALL @nsp_cpu
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[NE] @cpu_ok
  MOVI r1,0
cpu_ok:
  LA r2,#CPUVAR
  ST r1,r2,0
  ; ctx = CTX_BASE + cpu*CTX_STRIDE
  SHL r3,r1,13
  MOVI r4,#CTX_BASE
  ADD r3,r3,r4
  LA r2,#CTXVAR
  ST r3,r2,0
  ; private NanCore base = NC_BASE + cpu*NC_STRIDE
  MOVI r4,#NC_BASE
  SHL r5,r1,7
  ADD r4,r4,r5
  ADD r1,r3,r0
  ADD r2,r4,r0
  CALL @nsched_nc_base
  ; init one logical CPU with 4 task slots
  LA r1,#CTXVAR
  LD r1,r1,0
  MOVI r2,1
  ADD r3,r1,r0
  MOVI r4,#ARENA_OFF
  ADD r3,r3,r4
  MOVI r4,28
  MOVI r5,4
  ADD r6,r1,r0
  MOVI r7,#OPS_OFF
  ADD r6,r6,r7
  CALL @nsched_init
  CMP r1,r0
  JMP[NE] @bad
  LA r1,#CTXVAR
  LD r1,r1,0
  CALL @nsched_bind_nansmp
  CMP r1,r0
  JMP[NE] @bad
  ; tasks 0 and 1
  LA r1,#CTXVAR
  LD r1,r1,0
  MOVI r2,0
  MOVI r3,0
  MOVI r4,1
  MOVI r5,100
  MOVI r6,0
  CALL @nsched_task_add
  CMP r1,r0
  JMP[NE] @bad
  LA r1,#CTXVAR
  LD r1,r1,0
  MOVI r2,1
  MOVI r3,0
  MOVI r4,1
  MOVI r5,100
  MOVI r6,0
  CALL @nsched_task_add
  CMP r1,r0
  JMP[NE] @bad
  LA r1,#CTXVAR
  LD r1,r1,0
  MOVI r2,0
  MOVI r3,0
  CALL @nsched_push
  CMP r1,r0
  JMP[NE] @bad
  LA r1,#CTXVAR
  LD r1,r1,0
  MOVI r2,0
  MOVI r3,1
  CALL @nsched_push
  CMP r1,r0
  JMP[NE] @bad

  ; 8 rotations: pop, bump the task frame, tick, requeue if still current
  MOVI r10,0
loop:
  MOVI r2,64
  CMP r10,r2
  JMP[GE] @loop_done
  LA r1,#CTXVAR
  LD r1,r1,0
  MOVI r2,0
  CALL @nsched_pop
  MOVI r2,2
  CMP r1,r2
  JMP[GE] @bad
  LA r2,#LASTVAR
  ST r1,r2,0
  ; frame = ctx + FRAME_OFF + id*16
  LA r3,#CTXVAR
  LD r3,r3,0
  MOVI r4,#FRAME_OFF
  ADD r3,r3,r4
  SHL r4,r1,4
  ADD r3,r3,r4
  LD r5,r3,0
  ADD r5,r5,r13
  ST r5,r3,0
  ; tick and requeue if the policy kept the current task
  LA r1,#CTXVAR
  LD r1,r1,0
  MOVI r2,0
  CALL @nsched_tick
  LA r1,#CTXVAR
  LD r1,r1,0
  MOVI r2,0
  CALL @nsched_current
  MOVI r2,0xFFFF
  CMP r1,r2
  JMP[EQ] @no_pre
  LA r1,#CTXVAR
  LD r1,r1,0
  MOVI r2,0
  CALL @nsched_preempt
no_pre:
  ADDI r10,r10,1
  JMP @loop

loop_done:
  ; wait for the reschedule IPI so the transcript's ipi counter is exact
wait_ipi:
  MOVI r2,0x4E0E
  INL r1,r2
  CMP r1,r0
  JMP[EQ] @wait_ipi
  ; result pointer
  CALL @nsp_cpu
  SHL r2,r1,4
  MOVI r3,#RES_BASE
  ADD r2,r3,r2
  LA r3,#RESVAR
  ST r2,r3,0
  ; frame counts
  LA r3,#CTXVAR
  LD r3,r3,0
  MOVI r4,#FRAME_OFF
  ADD r4,r3,r4
  LD r5,r4,0
  ST r5,r2,0
  ADDI r4,r4,16
  LD r5,r4,0
  ST r5,r2,1
  MOVI r5,64
  ST r5,r2,2
  LA r5,#LASTVAR
  LD r5,r5,0
  ST r5,r2,3
  ; qlen
  LA r1,#CTXVAR
  LD r1,r1,0
  MOVI r2,0
  CALL @nsched_qlen
  LA r3,#RESVAR
  LD r3,r3,0
  ST r1,r3,4
  ; current
  LA r1,#CTXVAR
  LD r1,r1,0
  MOVI r2,0
  CALL @nsched_current
  LA r3,#RESVAR
  LD r3,r3,0
  ST r1,r3,5
  HALT

bad:
  MOVI r1,33
  PUTC r1
  HALT

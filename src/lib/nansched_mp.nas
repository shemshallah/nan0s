; nansched_mp.nas - pure-NaN per-CPU scheduler for NanCore records (F2).
;
; This layer sits between the immutable block runtime (NanCore records,
; src/lib/nancore.nas) and a policy caller such as nansched.nas.  Every CPU
; owns a FIFO in its 64-word record:
;
;   NC_QHEAD  encoded task id + 1, 0 = empty
;   NC_QTAIL  encoded tail
;   NC_QCOUNT runnable tasks
;   word 32   NSD_NC_CUR: current task id + 1, 0 = none
;   word 33   NSD_NC_LOCK: queue lock word
;
; Words 32/33 are the scheduler-owned extension of the NanCore record; the
; NanCore base fields (0..31) are untouched.  Stolen tasks are enqueued on the
; thief with the same FIFO.  Migration is a two-lock remove/enqueue: the
; source lock is held only for removal, the destination lock only for the
; insert, so a cross-migration cannot deadlock on both queues.
;
; Task records live in a caller-supplied arena.  The default record is 16
; words and the stride is configurable:
;
;   +0  state        0 free, 1 ready, 2 running, 3 done
;   +1  cpu         last/current CPU
;   +2  home        placement hint
;   +3  affinity    bit mask, bit n = CPU n (32 CPUs max in this slice)
;   +4  budget      ticks left in the current dispatch
;   +5  deadline    absolute tick, 0 = none
;   +6  next        encoded next task id + 1, 0 = end
;   +7  id          task id
;   +8  flags       bit0 deadline missed, bit1 migration pending
;   +9  mig_to      last/desired target CPU
;   +10 epoch       migration epoch when last moved
;   +11 magic       0x4E53 ("NS")
;   +12 quantum   +13 KV slab   +14 KV bytes   +15 KV node
;   +16 KV epoch  +17 KV owner CPU  +18 KV fence epoch (0 = committed)
;   +19 KV flags
;   +20 block key  +21 block epoch  +22 trap-frame base
;   +23 block counters (hits << 16 | misses)
;   +24 affinity bitmap pointer (128 words; 0 = use the 32-bit AFF fast path)
;   +25 admission class  +26 reserved ticks  +27 admission state
;   +28 live trace head (generation marker carried across migration)
;
; Context (caller supplied, NSD_C_WORDS header words + 8 stats words/CPU):
;
;   +0 cpus        +1 arena       +2 stride      +3 capacity
;   +4 ops table   +5 tick        +6 epoch       +7 pushes
;   +8 pops        +9 steals      +10 migrations +11 affinity rejects
;   +12 budgets    +13 deadlines  +14 preempts   +15 migration requests
;   +16 ipis       +17 nc_base (0 = default 0x400000)
;   +18 node map (per-CPU, 0 = none)   +19 KV-node steals
;   +20 SLIT distance matrix (N*N words, 0 = none)   +21 node count
;   +22 KV migrations   +23 admission table (6 words, 0 = disabled)
;   +24 per-CPU stats (8 words each)
;
; Per-CPU stats: +0 pushes, +1 pops, +2 steals in, +3 steals out,
;                +4 migrations in, +5 migrations out, +6 preemptions,
;                +7 ticks accounted.
;
; Ops table (6 word addresses):
;   +0 cas(addr,expected,new)->old
;   +1 fetch_add(addr,delta)->old
;   +2 fence()->0
;   +3 trylock(addr)->0 acquired / 1 busy
;   +4 unlock(addr)->0
;   +5 ipi(target)->0            (0 = no IPI transport)
;
; src/lib/nansched_nansmp.nas binds this table to nsp_cas, nsp_fetch_add,
; nsp_fence, nsp_trylock, nsp_unlock and nsp_ipi.  The test uses an
; equivalent single-thread shim so the same policy code runs under nan_cli.
;
; ABI: r0=0, r13=1, r14=SP, r15=link.  Public routines preserve r6..r12;
; results are in r1.  Return codes:
;   0 success, 1 affinity rejected, 2 busy/bad state, 3 bad argument,
;   4 not found, 5 stale KV generation, 0xFFFE current task busy (pop),
;   0xFFFF none.
;
; API:
;   nsched_init(ctx,cpus,arena,stride,capacity,ops) -> 0/3
;   nsched_task_add(ctx,id,home,affinity,budget,deadline) -> 0/3
;   nsched_push(ctx,cpu,id) -> 0/1/2/3
;   nsched_pop(ctx,cpu) -> id | 0xFFFE | 0xFFFF
;   nsched_steal(ctx,cpu) -> id | 0xFFFF
;   nsched_preempt(ctx,cpu) -> id | 0xFFFF
;   nsched_tick(ctx,cpu) -> 1 preempted / 0 accounted / 3 bad
;   nsched_migrate(ctx,id,from,to) -> 0/1/2/3/4
;   nsched_migrate_request(ctx,id,to) -> 0/1/2/3
;   nsched_affinity(ctx,id,mask) -> 0/2/3
;   nsched_affinity_wide(ctx,id,mask32,bitmap) -> 0/2/3
;   nsched_affinity_nc(ctx,id,node,bitmap) -> 0/2/3
;   nsched_affinity_get(ctx,id,cpu) -> 1/0/3
;   nsched_budget(ctx,id,value) -> 0/3
;   nsched_deadline(ctx,id,value) -> 0/3
;   nsched_trace(ctx,id,head) / nsched_trace_get(ctx,id,out) -> 0/3
;   nsched_admit_table(ctx,base) -> 0/3
;   nsched_admit(ctx,id,class,ticks) -> 0/2/3
;   nsched_admit_release(ctx,id) / nsched_admit_resume(ctx,id) -> 0/2/3
;   nsched_admit_get(ctx,id,out3) -> 0/3
;   nsched_kv(ctx,id,slab,bytes,node) -> 0/3
;   nsched_kv_get(ctx,id,out3) -> 0/3
;   nsched_kv_tier(ctx,id,tier) -> 0/3
;   nsched_kv_read(ctx,id,epoch,out3) -> 0/5/3
;   nsched_kv_commit(ctx,id,epoch) -> 0/5/3
;   nsched_block(ctx,id,key,epoch) / nsched_frame(ctx,id,base) -> 0/3
;   nsched_block_result(ctx,id,hit) / nsched_block_get(ctx,id,out4) -> 0/3
;   nsched_node_map(ctx,base) / nsched_cpu_node(ctx,cpu,node) -> 0/3
;   nsched_node_dist(ctx,matrix,count) -> 0/3
;   nsched_nc_base(ctx,base) -> 0; base=0 restores the default 0x400000
;   nsched_peek(ctx,cpu) -> id | 0xFFFF
;   nsched_current(ctx,cpu) -> id | 0xFFFF
;   nsched_qlen(ctx,cpu) -> count

; NanCore record shape (values mirror src/lib/nancore.nas).
.equ NC_TABLE       0x400000
.equ NC_STRIDE      64
.equ NC_MAX         4096
.equ NC_QHEAD       14
.equ NC_QTAIL       15
.equ NC_PREEMPT     26
.equ NC_QCOUNT      27
.equ NC_STEAL_HEAD  28
.equ NC_STEAL_TAIL  29
.equ NSD_NC_CUR     32
.equ NSD_NC_LOCK    33

; Scheduler context.
.equ NSD_C_CPUS     0
.equ NSD_C_ARENA    1
.equ NSD_C_STRIDE   2
.equ NSD_C_CAP      3
.equ NSD_C_OPS      4
.equ NSD_C_TICK     5
.equ NSD_C_EPOCH    6
.equ NSD_C_PUSHES   7
.equ NSD_C_POPS     8
.equ NSD_C_STEALS   9
.equ NSD_C_MIGS     10
.equ NSD_C_AFFREJ   11
.equ NSD_C_BUDGET   12
.equ NSD_C_DEADLINE 13
.equ NSD_C_PREEMPT  14
.equ NSD_C_MIGREQ   15
.equ NSD_C_IPIS     16
.equ NSD_C_NCBASE   17
.equ NSD_C_NODEMAP  18
.equ NSD_C_KVSTEALS 19
.equ NSD_C_DISTMAP  20
.equ NSD_C_NODES    21
.equ NSD_C_KVMIGS   22
.equ NSD_C_ADMIT    23
.equ NSD_C_STATS    24
.equ NSD_C_WORDS    24
.equ NSD_S_WORDS    8
.equ NSD_MAX_CPUS   4096

; Per-CPU stats fields.
.equ NSD_S_PUSH      0
.equ NSD_S_POP       1
.equ NSD_S_STEAL_IN  2
.equ NSD_S_STEAL_OUT 3
.equ NSD_S_MIG_IN    4
.equ NSD_S_MIG_OUT   5
.equ NSD_S_PREEMPT   6
.equ NSD_S_TICKS     7

; Ops table.
.equ NSD_OP_CAS      0
.equ NSD_OP_FADD     1
.equ NSD_OP_FENCE    2
.equ NSD_OP_LOCK     3
.equ NSD_OP_UNLOCK   4
.equ NSD_OP_IPI      5
.equ NSD_OP_WORDS    6

; Task record.
.equ NSD_T_STATE     0
.equ NSD_T_CPU       1
.equ NSD_T_HOME      2
.equ NSD_T_AFF       3
.equ NSD_T_BUDGET    4
.equ NSD_T_DEADLINE  5
.equ NSD_T_NEXT      6
.equ NSD_T_ID        7
.equ NSD_T_FLAGS     8
.equ NSD_T_MIGTO     9
.equ NSD_T_EPOCH     10
.equ NSD_T_MAGIC     11
.equ NSD_T_QUANTUM   12
.equ NSD_T_KVSLAB    13
.equ NSD_T_KVBYTES   14
.equ NSD_T_KVNODE    15
.equ NSD_T_KVEPOCH   16
.equ NSD_T_KVOWNER   17
.equ NSD_T_KVFENCE   18
.equ NSD_T_KVFLAGS   19
.equ NSD_T_BLOCKKEY  20
.equ NSD_T_BLOCKEPOCH 21
.equ NSD_T_FRAME     22
.equ NSD_T_BLOCKCTR  23
.equ NSD_T_AFFPTR    24
.equ NSD_T_ADMITCLASS 25
.equ NSD_T_ADMITTICKS 26
.equ NSD_T_ADMITSTATE 27
.equ NSD_T_TRACE     28
.equ NSD_T_WORDS     29
.equ NSD_MAGIC       0x4E53

; States and flags.
.equ NSD_FREE        0
.equ NSD_READY       1
.equ NSD_RUN         2
.equ NSD_DONE        3
.equ NSD_FENCE       4
.equ NSD_PARK        5
.equ NSD_HOT_TICKS   2
.equ NSD_URGENT_TICKS 2
.equ NSD_AFF_BITS    4096
.equ NSD_NC_NODE     21
.equ NSD_F_DEADLINE  1
.equ NSD_F_MIGRATE   2

; Return codes.
.equ NSD_OK          0
.equ NSD_AFF         1
.equ NSD_BUSY        2
.equ NSD_BAD         3
.equ NSD_NOENT       4
.equ NSD_STALE       5
.equ NSD_CURBUSY     0xFFFE
.equ NSD_NONE        0xFFFF

.equ NSD_FRAME       40
.equ NSD_FRAME_NEG   -40
.equ NSD_SFRAME      24
.equ NSD_SFRAME_NEG  -24

; ---------------------------------------------------------------------------
; Leaf helpers.  These may clobber r1..r12; callers keep live state in frames.
; nsd_rec r1=ctx r2=id -> r1=record address.
nsd_rec:
  LD r3,r1,#NSD_C_ARENA
  LD r4,r1,#NSD_C_STRIDE
  MUL r2,r2,r4
  ADD r1,r3,r2
  RET

; nsd_nc r1=ctx r2=cpu -> r1=NanCore record address.
nsd_nc:
  SHL r3,r2,6
  LD r4,r1,#NSD_C_NCBASE
  CMP r4,r0
  JMP[NE] @nsd_nc_base
  LA r4,#NC_TABLE
nsd_nc_base:
  ADD r1,r4,r3
  RET

; nsd_stats r1=ctx r2=cpu -> r1=first per-CPU stat word.
nsd_stats:
  SHL r3,r2,3
  ADD r1,r1,r3
  ADDI r1,r1,#NSD_C_STATS
  RET

; nsd_cpu_bit r1=cpu -> r1=1<<cpu.
nsd_cpu_bit:
  ADD r2,r1,r0
  MOVI r1,1
  MOVI r3,0
nsd_cb_loop:
  CMP r3,r2
  JMP[GE] @nsd_cb_done
  SHL r1,r1,1
  ADDI r3,r3,1
  JMP @nsd_cb_loop
nsd_cb_done:
  RET

; nsd_aff_test r1=mask32 r2=bitmap r3=cpu -> r1=1/0.
nsd_aff_test:
  MOVI r4,32
  CMP r3,r4
  JMP[GE] @nsd_at_wide
  MOVI r4,1
  MOVI r5,0
nsd_at_fast:
  CMP r5,r3
  JMP[GE] @nsd_at_ftest
  SHL r4,r4,1
  ADDI r5,r5,1
  JMP @nsd_at_fast
nsd_at_ftest:
  BOOL.8 r4,r4,r1
  CMP r4,r0
  JMP[EQ] @nsd_at_no
  MOVI r1,1
  RET
nsd_at_wide:
  CMP r2,r0
  JMP[EQ] @nsd_at_no
  SHR r4,r3,5
  ADD r2,r2,r4
  LD r2,r2,0
  MOVI r4,31
  BOOL.8 r5,r3,r4
  MOVI r4,1
  MOVI r6,0
nsd_at_wsh:
  CMP r6,r5
  JMP[GE] @nsd_at_wtest
  SHL r4,r4,1
  ADDI r6,r6,1
  JMP @nsd_at_wsh
nsd_at_wtest:
  BOOL.8 r2,r2,r4
  CMP r2,r0
  JMP[EQ] @nsd_at_no
  MOVI r1,1
  RET
nsd_at_no:
  MOVI r1,0
  RET

; nsd_aff_ok r1=rec r2=cpu -> r1=1/0.  Tail-jumps to the tester.
nsd_aff_ok:
  ADD r7,r2,r0
  LD r2,r1,#NSD_T_AFF
  LD r1,r1,#NSD_T_AFFPTR
  ADD r3,r7,r0
  ADD r7,r1,r0
  ADD r1,r2,r0
  ADD r2,r7,r0
  JMP @nsd_aff_test

; nsd_fadd r1=ctx r2=addr r3=delta -> r1=old payload.
nsd_fadd:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  ST r3,r14,3
  LD r4,r1,#NSD_C_OPS
  LD r5,r4,#NSD_OP_FADD
  LD r1,r14,2
  LD r2,r14,3
  CALLR r5
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; nsd_fence r1=ctx -> 0.
nsd_fence:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  LD r2,r1,#NSD_C_OPS
  LD r3,r2,#NSD_OP_FENCE
  CALLR r3
  MOVI r1,0
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; nsd_stat_global r1=ctx r2=context offset -> 0.
nsd_stat_global:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  ADD r2,r1,r2
  MOVI r3,1
  CALL @nsd_fadd
  MOVI r1,0
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; nsd_stat_cpu r1=ctx r2=cpu r3=field -> 0.
nsd_stat_cpu:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  ST r3,r14,3
  CALL @nsd_stats
  LD r2,r14,3
  ADD r2,r1,r2
  LD r1,r14,1
  MOVI r3,1
  CALL @nsd_fadd
  MOVI r1,0
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; nsd_lock r1=ctx r2=cpu -> 0.  Spin on the ops trylock (nsp_trylock is CAS).
nsd_lock:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  LD r1,r14,1
  CALL @nsd_nc
  ADDI r1,r1,#NSD_NC_LOCK
  ST r1,r14,3
nsd_lock_loop:
  LD r1,r14,1
  LD r2,r1,#NSD_C_OPS
  LD r3,r2,#NSD_OP_LOCK
  LD r1,r14,3
  CALLR r3
  CMP r1,r0
  JMP[EQ] @nsd_lock_done
  LD r1,r14,1
  CALL @nsd_fence
  JMP @nsd_lock_loop
nsd_lock_done:
  MOVI r1,0
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; nsd_unlock r1=ctx r2=cpu -> 0.
nsd_unlock:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  LD r1,r14,1
  CALL @nsd_nc
  ADDI r1,r1,#NSD_NC_LOCK
  ST r1,r14,3
  LD r1,r14,1
  LD r2,r1,#NSD_C_OPS
  LD r3,r2,#NSD_OP_UNLOCK
  LD r1,r14,3
  CALLR r3
  LD r1,r14,1
  CALL @nsd_fence
  MOVI r1,0
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; nsd_enqueue_locked r1=ctx r2=cpu r3=id -> 0.  Queue lock must be held.
nsd_enqueue_locked:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  ST r3,r14,3
  LD r1,r14,1
  CALL @nsd_nc
  ST r1,r14,4
  LD r1,r14,1
  LD r2,r14,3
  CALL @nsd_rec
  ST r1,r14,5
  LD r3,r14,3
  ADDI r3,r3,1
  ST r3,r14,6
  LD r1,r14,4
  LD r2,r1,#NC_QCOUNT
  CMP r2,r0
  JMP[NE] @nsd_eq_tail
  LD r1,r14,4
  LD r3,r14,6
  ST r3,r1,#NC_QHEAD
  ST r3,r1,#NC_QTAIL
  JMP @nsd_eq_link
nsd_eq_tail:
  LD r2,r1,#NC_QTAIL
  SUB r2,r2,r13
  ST r2,r14,7
  LD r1,r14,1
  CALL @nsd_rec
  LD r3,r14,6
  ST r3,r1,#NSD_T_NEXT
  LD r1,r14,4
  LD r3,r14,6
  ST r3,r1,#NC_QTAIL
nsd_eq_link:
  LD r1,r14,5
  ST r0,r1,#NSD_T_NEXT
  LD r1,r14,4
  LD r2,r1,#NC_QCOUNT
  ADDI r2,r2,1
  ST r2,r1,#NC_QCOUNT
  MOVI r1,0
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; nsd_push_head_locked r1=ctx r2=cpu r3=id -> 0.  Queue lock must be held.
nsd_push_head_locked:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  ST r3,r14,3
  LD r1,r14,1
  CALL @nsd_nc
  ST r1,r14,4
  LD r1,r14,1
  LD r2,r14,3
  CALL @nsd_rec
  ST r1,r14,5
  LD r3,r14,3
  ADDI r3,r3,1
  ST r3,r14,6
  LD r1,r14,4
  LD r2,r1,#NC_QHEAD
  ST r2,r14,7
  LD r5,r14,5
  ST r2,r5,#NSD_T_NEXT
  LD r5,r14,6
  LD r1,r14,4
  ST r5,r1,#NC_QHEAD
  LD r2,r1,#NC_QCOUNT
  CMP r2,r0
  JMP[NE] @nsd_ph_count
  ST r5,r1,#NC_QTAIL
nsd_ph_count:
  ADDI r2,r2,1
  ST r2,r1,#NC_QCOUNT
  MOVI r1,0
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; nsd_dequeue_locked r1=ctx r2=cpu -> r1=id or NSD_NONE.
nsd_dequeue_locked:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  LD r1,r14,1
  CALL @nsd_nc
  ST r1,r14,3
  LD r2,r1,#NC_QHEAD
  CMP r2,r0
  JMP[EQ] @nsd_dq_none
  ST r2,r14,4
  SUB r3,r2,r13
  ST r3,r14,5
  LD r1,r14,1
  ADD r2,r3,r0
  CALL @nsd_rec
  ST r1,r14,6
  LD r2,r1,#NSD_T_NEXT
  ST r2,r14,7
  LD r3,r14,3
  ST r2,r3,#NC_QHEAD
  CMP r2,r0
  JMP[NE] @nsd_dq_tail
  LD r3,r14,3
  ST r0,r3,#NC_QTAIL
nsd_dq_tail:
  LD r1,r14,6
  ST r0,r1,#NSD_T_NEXT
  LD r1,r14,3
  LD r2,r1,#NC_QCOUNT
  CMP r2,r0
  JMP[EQ] @nsd_dq_zero
  SUB r2,r2,r13
  ST r2,r1,#NC_QCOUNT
nsd_dq_zero:
  LD r1,r14,5
  JMP @nsd_dq_out
nsd_dq_none:
  MOVI r1,#NSD_NONE
nsd_dq_out:
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; nsd_remove_locked r1=ctx r2=cpu r3=id -> 0 found / 4 not found.
; Removes one task from a FIFO without touching state or stats.
nsd_remove_locked:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  ST r3,r14,3
  LD r1,r14,1
  CALL @nsd_nc
  ST r1,r14,4
  LD r2,r14,3
  ADDI r2,r2,1
  ST r2,r14,5
  LD r1,r14,4
  LD r3,r1,#NC_QHEAD
  CMP r3,r0
  JMP[EQ] @nsd_rm_noent
  LD r2,r14,5
  CMP r3,r2
  JMP[NE] @nsd_rm_scan
  LD r1,r14,1
  LD r2,r14,2
  CALL @nsd_dequeue_locked
  MOVI r1,0
  JMP @nsd_rm_out
nsd_rm_scan:
  ST r3,r14,6
nsd_rm_loop:
  LD r2,r14,6
  SUB r2,r2,r13
  LD r1,r14,1
  CALL @nsd_rec
  ST r1,r14,7
  LD r3,r1,#NSD_T_NEXT
  CMP r3,r0
  JMP[EQ] @nsd_rm_noent
  LD r2,r14,5
  CMP r3,r2
  JMP[EQ] @nsd_rm_hit
  ST r3,r14,6
  JMP @nsd_rm_loop
nsd_rm_hit:
  SUB r2,r3,r13
  LD r1,r14,1
  CALL @nsd_rec
  ST r1,r14,8
  LD r3,r1,#NSD_T_NEXT
  LD r2,r14,7
  ST r3,r2,#NSD_T_NEXT
  LD r1,r14,4
  LD r3,r1,#NC_QTAIL
  LD r2,r14,5
  CMP r3,r2
  JMP[NE] @nsd_rm_tail_ok
  LD r3,r14,6
  ST r3,r1,#NC_QTAIL
nsd_rm_tail_ok:
  LD r2,r1,#NC_QCOUNT
  CMP r2,r0
  JMP[EQ] @nsd_rm_count_ok
  SUB r2,r2,r13
  ST r2,r1,#NC_QCOUNT
nsd_rm_count_ok:
  LD r1,r14,8
  ST r0,r1,#NSD_T_NEXT
  MOVI r1,0
  JMP @nsd_rm_out
nsd_rm_noent:
  MOVI r1,#NSD_NOENT
nsd_rm_out:
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; nsd_ipi r1=ctx r2=target -> 0.  Optional transport; counts requests.
nsd_ipi:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  LD r3,r1,#NSD_C_OPS
  LD r3,r3,#NSD_OP_IPI
  CMP r3,r0
  JMP[EQ] @nsd_ipi_out
  ADD r1,r2,r0
  CALLR r3
  LD r1,r14,1
  MOVI r2,#NSD_C_IPIS
  CALL @nsd_stat_global
nsd_ipi_out:
  MOVI r1,0
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nsched_init ctx,cpus,arena,stride,capacity,ops -> 0/3.
nsched_init:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  ST r3,r14,10
  ST r4,r14,11
  ST r5,r14,12
  ST r6,r14,13
  CMP r1,r0
  JMP[EQ] @nsd_init_bad
  CMP r2,r0
  JMP[EQ] @nsd_init_bad
  MOVI r7,#NSD_MAX_CPUS
  CMP r2,r7
  JMP[GT] @nsd_init_bad
  CMP r3,r0
  JMP[EQ] @nsd_init_bad
  MOVI r7,#NSD_T_WORDS
  CMP r4,r7
  JMP[LT] @nsd_init_bad
  CMP r5,r0
  JMP[EQ] @nsd_init_bad
  CMP r6,r0
  JMP[EQ] @nsd_init_bad
  ST r2,r1,#NSD_C_CPUS
  ST r3,r1,#NSD_C_ARENA
  ST r4,r1,#NSD_C_STRIDE
  ST r5,r1,#NSD_C_CAP
  ST r6,r1,#NSD_C_OPS
  MOVI r2,#NSD_C_TICK
  MOVI r3,#NSD_C_WORDS
nsd_init_hdr:
  CMP r2,r3
  JMP[GE] @nsd_init_hdr_done
  MOVI r7,#NSD_C_NCBASE
  CMP r2,r7
  JMP[EQ] @nsd_init_hdr_next
  ADD r4,r1,r2
  ST r0,r4,0
nsd_init_hdr_next:
  ADDI r2,r2,1
  JMP @nsd_init_hdr
nsd_init_hdr_done:
  MOVI r6,0
  ST r6,r14,14
nsd_init_cpu:
  LD r6,r14,14
  LD r7,r14,9
  CMP r6,r7
  JMP[GE] @nsd_init_ok
  LD r1,r14,8
  ADD r2,r6,r0
  CALL @nsd_nc
  ST r0,r1,#NC_QHEAD
  ST r0,r1,#NC_QTAIL
  ST r0,r1,#NC_QCOUNT
  ST r0,r1,#NC_STEAL_HEAD
  ST r0,r1,#NC_STEAL_TAIL
  ST r0,r1,#NSD_NC_CUR
  ST r0,r1,#NSD_NC_LOCK
  ST r0,r1,#NC_PREEMPT
  LD r1,r14,8
  ADD r2,r6,r0
  CALL @nsd_stats
  ST r0,r1,0
  ST r0,r1,1
  ST r0,r1,2
  ST r0,r1,3
  ST r0,r1,4
  ST r0,r1,5
  ST r0,r1,6
  ST r0,r1,7
  LD r6,r14,14
  ADDI r6,r6,1
  ST r6,r14,14
  JMP @nsd_init_cpu
nsd_init_ok:
  MOVI r1,0
  JMP @nsd_init_out
nsd_init_bad:
  MOVI r1,#NSD_BAD
nsd_init_out:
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
; nsched_nc_base ctx,base -> 0.  Call before nsched_init to use a private
; NanCore table; 0 restores the default 0x400000.
nsched_nc_base:
  ST r2,r1,#NSD_C_NCBASE
  MOVI r1,0
  RET

; nsched_task_add ctx,id,home,affinity,budget,deadline -> 0/3.
nsched_task_add:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  ST r3,r14,10
  ST r4,r14,11
  ST r5,r14,12
  ST r6,r14,13
  CMP r1,r0
  JMP[EQ] @nsd_ta_bad
  LD r7,r1,#NSD_C_CAP
  CMP r2,r7
  JMP[GE] @nsd_ta_bad
  LD r7,r1,#NSD_C_CPUS
  CMP r3,r7
  JMP[GE] @nsd_ta_bad
  CMP r4,r0
  JMP[EQ] @nsd_ta_bad
  CALL @nsd_rec
  ST r1,r14,14
  ST r0,r1,#NSD_T_STATE
  LD r3,r14,10
  ST r3,r1,#NSD_T_CPU
  ST r3,r1,#NSD_T_HOME
  LD r3,r14,11
  ST r3,r1,#NSD_T_AFF
  LD r3,r14,12
  ST r3,r1,#NSD_T_BUDGET
  ST r3,r1,#NSD_T_QUANTUM
  LD r3,r14,13
  ST r3,r1,#NSD_T_DEADLINE
  ST r0,r1,#NSD_T_KVSLAB
  ST r0,r1,#NSD_T_KVBYTES
  ST r0,r1,#NSD_T_KVNODE
  ST r0,r1,#NSD_T_KVEPOCH
  MOVI r3,#NSD_NONE
  ST r3,r1,#NSD_T_KVOWNER
  ST r0,r1,#NSD_T_KVFENCE
  ST r0,r1,#NSD_T_KVFLAGS
  ST r0,r1,#NSD_T_BLOCKKEY
  ST r0,r1,#NSD_T_BLOCKEPOCH
  ST r0,r1,#NSD_T_FRAME
  ST r0,r1,#NSD_T_BLOCKCTR
  ST r0,r1,#NSD_T_AFFPTR
  ST r0,r1,#NSD_T_ADMITCLASS
  ST r0,r1,#NSD_T_ADMITTICKS
  ST r0,r1,#NSD_T_ADMITSTATE
  ST r0,r1,#NSD_T_TRACE
  ST r0,r1,#NSD_T_NEXT
  LD r3,r14,9
  ST r3,r1,#NSD_T_ID
  ST r0,r1,#NSD_T_FLAGS
  MOVI r3,#NSD_NONE
  ST r3,r1,#NSD_T_MIGTO
  ST r0,r1,#NSD_T_EPOCH
  MOVI r3,#NSD_MAGIC
  ST r3,r1,#NSD_T_MAGIC
  MOVI r1,0
  JMP @nsd_ta_out
nsd_ta_bad:
  MOVI r1,#NSD_BAD
nsd_ta_out:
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
; nsched_affinity ctx,id,mask -> 0/2/3.
nsched_affinity:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  ST r3,r14,10
  CMP r1,r0
  JMP[EQ] @nsd_af_bad
  CMP r3,r0
  JMP[EQ] @nsd_af_bad
  LD r7,r1,#NSD_C_CAP
  CMP r2,r7
  JMP[GE] @nsd_af_bad
  CALL @nsd_rec
  ST r1,r14,11
  LD r3,r1,#NSD_T_MAGIC
  MOVI r4,#NSD_MAGIC
  CMP r3,r4
  JMP[NE] @nsd_af_bad
  LD r3,r1,#NSD_T_STATE
  CMP r3,r0
  JMP[EQ] @nsd_af_set
  CMP r3,r13
  JMP[EQ] @nsd_af_check
  MOVI r4,#NSD_RUN
  CMP r3,r4
  JMP[NE] @nsd_af_set
nsd_af_check:
  LD r4,r1,#NSD_T_CPU
  LD r1,r14,10
  MOVI r2,0
  ADD r3,r4,r0
  CALL @nsd_aff_test
  CMP r1,r0
  JMP[NE] @nsd_af_set
  MOVI r1,#NSD_BUSY
  JMP @nsd_af_out
nsd_af_set:
  LD r1,r14,11
  LD r3,r14,10
  ST r3,r1,#NSD_T_AFF
  ST r0,r1,#NSD_T_AFFPTR
  MOVI r1,0
  JMP @nsd_af_out
nsd_af_bad:
  MOVI r1,#NSD_BAD
nsd_af_out:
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
; nsched_affinity_wide ctx,id,mask32,bitmap -> 0/2/3.
; bitmap is a 128-word (4096-bit) array or 0 for the fast path alone.
nsched_affinity_wide:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  ST r3,r14,10
  ST r4,r14,11
  CMP r1,r0
  JMP[EQ] @nsd_aw_bad
  CMP r3,r0
  JMP[NE] @nsd_aw_have
  CMP r4,r0
  JMP[EQ] @nsd_aw_bad
nsd_aw_have:
  LD r7,r1,#NSD_C_CAP
  CMP r2,r7
  JMP[GE] @nsd_aw_bad
  CALL @nsd_rec
  ST r1,r14,12
  LD r3,r1,#NSD_T_MAGIC
  MOVI r4,#NSD_MAGIC
  CMP r3,r4
  JMP[NE] @nsd_aw_bad
  LD r3,r1,#NSD_T_STATE
  CMP r3,r0
  JMP[EQ] @nsd_aw_set
  CMP r3,r13
  JMP[EQ] @nsd_aw_check
  MOVI r4,#NSD_RUN
  CMP r3,r4
  JMP[NE] @nsd_aw_set
nsd_aw_check:
  LD r4,r1,#NSD_T_CPU
  LD r1,r14,10
  LD r2,r14,11
  ADD r3,r4,r0
  CALL @nsd_aff_test
  CMP r1,r0
  JMP[NE] @nsd_aw_set
  MOVI r1,#NSD_BUSY
  JMP @nsd_aw_out
nsd_aw_set:
  LD r1,r14,12
  LD r3,r14,10
  ST r3,r1,#NSD_T_AFF
  LD r3,r14,11
  ST r3,r1,#NSD_T_AFFPTR
  MOVI r1,0
  JMP @nsd_aw_out
nsd_aw_bad:
  MOVI r1,#NSD_BAD
nsd_aw_out:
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

; nsched_affinity_nc ctx,id,node,bitmap -> 0/2/3.
; Builds the task affinity from CPUs whose NanCore NC_NODE equals node.
nsched_affinity_nc:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  ST r3,r14,10
  ST r4,r14,11
  CMP r1,r0
  JMP[EQ] @nsd_anc_bad
  CMP r4,r0
  JMP[EQ] @nsd_anc_bad
  LD r7,r1,#NSD_C_CAP
  CMP r2,r7
  JMP[GE] @nsd_anc_bad
  CALL @nsd_rec
  ST r1,r14,12
  LD r3,r1,#NSD_T_MAGIC
  MOVI r4,#NSD_MAGIC
  CMP r3,r4
  JMP[NE] @nsd_anc_bad
  ; zero the 128-word bitmap
  LD r5,r14,11
  MOVI r3,0
  MOVI r4,128
nsd_anc_zero:
  CMP r3,r4
  JMP[GE] @nsd_anc_scan
  ADD r6,r5,r3
  ST r0,r6,0
  ADDI r3,r3,1
  JMP @nsd_anc_zero
nsd_anc_scan:
  ST r0,r14,13
  ST r0,r14,14
  ST r0,r14,16
nsd_anc_loop:
  LD r3,r14,13
  LD r4,r14,8
  LD r4,r4,#NSD_C_CPUS
  CMP r3,r4
  JMP[GE] @nsd_anc_done
  LD r1,r14,8
  ADD r2,r3,r0
  CALL @nsd_nc
  LD r3,r1,#NSD_NC_NODE
  LD r4,r14,10
  CMP r3,r4
  JMP[NE] @nsd_anc_next
  LD r1,r14,13
  MOVI r4,31
  BOOL.8 r1,r1,r4
  CALL @nsd_cpu_bit
  ST r1,r14,15
  LD r3,r14,13
  MOVI r4,32
  CMP r3,r4
  JMP[GE] @nsd_anc_wide
  LD r4,r14,16
  BOOL.14 r4,r4,r1
  ST r4,r14,16
  JMP @nsd_anc_mark
nsd_anc_wide:
  LD r4,r14,11
  SHR r5,r3,5
  ADD r4,r4,r5
  LD r5,r4,0
  LD r6,r14,15
  BOOL.14 r5,r5,r6
  ST r5,r4,0
nsd_anc_mark:
  MOVI r3,1
  ST r3,r14,14
nsd_anc_next:
  LD r3,r14,13
  ADD r3,r3,r13
  ST r3,r14,13
  JMP @nsd_anc_loop
nsd_anc_done:
  LD r3,r14,14
  CMP r3,r0
  JMP[EQ] @nsd_anc_bad
  ; a READY/RUN task must still be allowed on its current CPU
  LD r1,r14,12
  LD r3,r1,#NSD_T_STATE
  CMP r3,r0
  JMP[EQ] @nsd_anc_set
  CMP r3,r13
  JMP[EQ] @nsd_anc_check
  MOVI r4,#NSD_RUN
  CMP r3,r4
  JMP[NE] @nsd_anc_set
nsd_anc_check:
  LD r4,r1,#NSD_T_CPU
  LD r1,r14,16
  LD r2,r14,11
  ADD r3,r4,r0
  CALL @nsd_aff_test
  CMP r1,r0
  JMP[NE] @nsd_anc_set
  MOVI r1,#NSD_BUSY
  JMP @nsd_anc_out
nsd_anc_set:
  LD r1,r14,12
  LD r3,r14,16
  ST r3,r1,#NSD_T_AFF
  LD r3,r14,11
  ST r3,r1,#NSD_T_AFFPTR
  MOVI r1,0
  JMP @nsd_anc_out
nsd_anc_bad:
  MOVI r1,#NSD_BAD
nsd_anc_out:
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

; nsched_affinity_get ctx,id,cpu -> 1/0/3.  cpu may be up to 4095.
nsched_affinity_get:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  ST r3,r14,3
  CMP r1,r0
  JMP[EQ] @nsd_ag_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_ag_bad
  LD r6,r14,3
  MOVI r7,#NSD_AFF_BITS
  CMP r6,r7
  JMP[GE] @nsd_ag_bad
  LD r1,r14,1
  LD r2,r14,2
  CALL @nsd_rec
  LD r2,r14,3
  CALL @nsd_aff_ok
  JMP @nsd_ag_out
nsd_ag_bad:
  MOVI r1,#NSD_BAD
nsd_ag_out:
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nsched_budget ctx,id,value -> 0/3.  Sets ticks left, not the quantum.
nsched_budget:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r1,r14,1
  ST r2,r14,2
  ST r3,r14,3
  CMP r1,r0
  JMP[EQ] @nsd_bud_bad
  LD r4,r1,#NSD_C_CAP
  CMP r2,r4
  JMP[GE] @nsd_bud_bad
  CALL @nsd_rec
  LD r3,r14,3
  ST r3,r1,#NSD_T_BUDGET
  MOVI r1,0
  JMP @nsd_bud_out
nsd_bud_bad:
  MOVI r1,#NSD_BAD
nsd_bud_out:
  ADDI r14,r14,#NSD_FRAME_NEG
  LD r15,r14,0
  RET

; nsched_deadline ctx,id,tick -> 0/3.
nsched_deadline:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r1,r14,1
  ST r2,r14,2
  ST r3,r14,3
  CMP r1,r0
  JMP[EQ] @nsd_dl_bad
  LD r4,r1,#NSD_C_CAP
  CMP r2,r4
  JMP[GE] @nsd_dl_bad
  CALL @nsd_rec
  LD r3,r14,3
  ST r3,r1,#NSD_T_DEADLINE
  MOVI r1,0
  JMP @nsd_dl_out
nsd_dl_bad:
  MOVI r1,#NSD_BAD
nsd_dl_out:
  ADDI r14,r14,#NSD_FRAME_NEG
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nsched_node_dist ctx,matrix,count -> 0/3.
; matrix is count*count words in SLIT order (row-major, 10..254 reachable,
; 255 unreachable); 0 disables distance-aware victim selection.  The matrix is
; usually the SLIT block imported by nnuma (N words of header followed by
; N*N distances, so the caller passes the matrix start and N).
nsched_node_dist:
  CMP r1,r0
  JMP[EQ] @nsd_nd_bad
  CMP r3,r0
  JMP[EQ] @nsd_nd_clear
  MOVI r4,64
  CMP r3,r4
  JMP[GT] @nsd_nd_bad
  CMP r2,r0
  JMP[EQ] @nsd_nd_bad
  ST r2,r1,#NSD_C_DISTMAP
  ST r3,r1,#NSD_C_NODES
  MOVI r1,0
  RET
nsd_nd_clear:
  ST r0,r1,#NSD_C_DISTMAP
  ST r0,r1,#NSD_C_NODES
  MOVI r1,0
  RET
nsd_nd_bad:
  MOVI r1,#NSD_BAD
  RET

; ---------------------------------------------------------------------------
; nsched_trace ctx,id,head -> 0/3.
nsched_trace:
  CMP r1,r0
  JMP[EQ] @nsd_tr_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_tr_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  ST r3,r6,#NSD_T_TRACE
  MOVI r1,0
  RET
nsd_tr_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_trace_get ctx,id,out -> 0/3.
nsched_trace_get:
  CMP r1,r0
  JMP[EQ] @nsd_trg_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_trg_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  LD r7,r6,#NSD_T_TRACE
  ST r7,r3,0
  MOVI r1,0
  RET
nsd_trg_bad:
  MOVI r1,#NSD_BAD
  RET

; ---------------------------------------------------------------------------
; nsched_admit_table ctx,base -> 0/3.  base = [cap0,cap1,cap2,used0,used1,used2].
nsched_admit_table:
  CMP r1,r0
  JMP[EQ] @nsd_atb_bad
  ST r2,r1,#NSD_C_ADMIT
  MOVI r1,0
  RET
nsd_atb_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_admit ctx,id,class,ticks -> 0/2/3.
; class 0=interactive, 1=batch, 2=speculative.  Each class has its own
; reserved capacity, so speculative calls cannot consume interactive budget.
nsched_admit:
  CMP r1,r0
  JMP[EQ] @nsd_adm_bad
  LD r6,r1,#NSD_C_ADMIT
  CMP r6,r0
  JMP[EQ] @nsd_adm_bad
  LD r7,r1,#NSD_C_CAP
  CMP r2,r7
  JMP[GE] @nsd_adm_bad
  MOVI r7,2
  CMP r3,r7
  JMP[GT] @nsd_adm_bad
  CMP r4,r0
  JMP[EQ] @nsd_adm_bad
  LD r7,r1,#NSD_C_ARENA
  LD r5,r1,#NSD_C_STRIDE
  MUL r2,r2,r5
  ADD r7,r7,r2
  LD r5,r7,#NSD_T_STATE
  CMP r5,r0
  JMP[NE] @nsd_adm_busy
  ADD r2,r3,r0
  ADD r5,r6,r3
  LD r5,r5,0
  ADDI r3,r3,3
  ADD r6,r6,r3
  LD r3,r6,0
  SUB r5,r5,r3
  CMP r4,r5
  JMP[GT] @nsd_adm_busy
  ADD r3,r3,r4
  ST r3,r6,0
  ST r2,r7,#NSD_T_ADMITCLASS
  ST r4,r7,#NSD_T_ADMITTICKS
  MOVI r3,1
  ST r3,r7,#NSD_T_ADMITSTATE
  MOVI r1,0
  RET
nsd_adm_busy:
  MOVI r1,#NSD_BUSY
  RET
nsd_adm_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_admit_release ctx,id -> 0/3.
nsched_admit_release:
  CMP r1,r0
  JMP[EQ] @nsd_adr_bad
  LD r6,r1,#NSD_C_ADMIT
  CMP r6,r0
  JMP[EQ] @nsd_adr_bad
  LD r7,r1,#NSD_C_CAP
  CMP r2,r7
  JMP[GE] @nsd_adr_bad
  LD r7,r1,#NSD_C_ARENA
  LD r5,r1,#NSD_C_STRIDE
  MUL r2,r2,r5
  ADD r7,r7,r2
  LD r5,r7,#NSD_T_ADMITSTATE
  CMP r5,r13
  JMP[NE] @nsd_adr_ok
  LD r3,r7,#NSD_T_ADMITCLASS
  LD r4,r7,#NSD_T_ADMITTICKS
  ADDI r3,r3,3
  ADD r6,r6,r3
  LD r3,r6,0
  SUB r3,r3,r4
  CMP r3,r0
  JMP[GE] @nsd_adr_store
  MOVI r3,0
nsd_adr_store:
  ST r3,r6,0
  ST r0,r7,#NSD_T_ADMITSTATE
  ST r0,r7,#NSD_T_ADMITCLASS
  ST r0,r7,#NSD_T_ADMITTICKS
nsd_adr_ok:
  MOVI r1,0
  RET
nsd_adr_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_admit_resume ctx,id -> 0/2/3.
nsched_admit_resume:
  CMP r1,r0
  JMP[EQ] @nsd_ars_bad
  LD r6,r1,#NSD_C_ADMIT
  CMP r6,r0
  JMP[EQ] @nsd_ars_bad
  LD r7,r1,#NSD_C_CAP
  CMP r2,r7
  JMP[GE] @nsd_ars_bad
  LD r7,r1,#NSD_C_ARENA
  LD r5,r1,#NSD_C_STRIDE
  MUL r2,r2,r5
  ADD r7,r7,r2
  MOVI r5,2
  LD r3,r7,#NSD_T_ADMITSTATE
  CMP r3,r5
  JMP[NE] @nsd_ars_busy
  LD r3,r7,#NSD_T_ADMITCLASS
  LD r4,r7,#NSD_T_ADMITTICKS
  ADD r5,r6,r3
  LD r5,r5,0
  ADDI r3,r3,3
  ADD r6,r6,r3
  LD r3,r6,0
  ADD r2,r3,r4
  CMP r2,r5
  JMP[GT] @nsd_ars_busy
  ST r2,r6,0
  MOVI r3,1
  ST r3,r7,#NSD_T_ADMITSTATE
  ST r0,r7,#NSD_T_STATE
  MOVI r1,0
  RET
nsd_ars_busy:
  MOVI r1,#NSD_BUSY
  RET
nsd_ars_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_admit_get ctx,id,out(3) -> 0/3.  out = class,ticks,state.
nsched_admit_get:
  CMP r1,r0
  JMP[EQ] @nsd_adg_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_adg_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  LD r7,r6,#NSD_T_ADMITCLASS
  ST r7,r3,0
  LD r7,r6,#NSD_T_ADMITTICKS
  ST r7,r3,1
  LD r7,r6,#NSD_T_ADMITSTATE
  ST r7,r3,2
  MOVI r1,0
  RET
nsd_adg_bad:
  MOVI r1,#NSD_BAD
  RET

; ---------------------------------------------------------------------------
; nsched_kv ctx,id,slab,bytes,node -> 0/3.
nsched_kv:
  CMP r1,r0
  JMP[EQ] @nsd_kv_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_kv_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  ST r3,r6,#NSD_T_KVSLAB
  ST r4,r6,#NSD_T_KVBYTES
  ST r5,r6,#NSD_T_KVNODE
  LD r7,r6,#NSD_T_KVEPOCH
  ADD r7,r7,r13
  ST r7,r6,#NSD_T_KVEPOCH
  ST r0,r6,#NSD_T_KVFENCE
  LD r7,r6,#NSD_T_CPU
  ST r7,r6,#NSD_T_KVOWNER
  ST r0,r6,#NSD_T_KVFLAGS
  MOVI r1,0
  RET
nsd_kv_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_kv_tier ctx,id,tier -> 0/3.  tier 0=HBM 1=CXL 2=PMEM 3=reclaim.
nsched_kv_tier:
  CMP r1,r0
  JMP[EQ] @nsd_kvt_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_kvt_bad
  MOVI r6,3
  CMP r3,r6
  JMP[GT] @nsd_kvt_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  LD r7,r6,#NSD_T_KVFLAGS
  SHR r7,r7,2
  SHL r7,r7,2
  BOOL.14 r7,r7,r3
  ST r7,r6,#NSD_T_KVFLAGS
  MOVI r1,0
  RET
nsd_kvt_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_kv_get ctx,id,out(3) -> 0/3.
nsched_kv_get:
  CMP r1,r0
  JMP[EQ] @nsd_kvg_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_kvg_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  LD r7,r6,#NSD_T_KVSLAB
  ST r7,r3,0
  LD r7,r6,#NSD_T_KVBYTES
  ST r7,r3,1
  LD r7,r6,#NSD_T_KVNODE
  ST r7,r3,2
  MOVI r1,0
  RET
nsd_kvg_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_kv_read ctx,id,epoch,out(3) -> 0 / NSD_STALE / NSD_BAD.
; Rejects a generation that is not current, or a migration whose destination
; fence has not committed yet.
nsched_kv_read:
  CMP r1,r0
  JMP[EQ] @nsd_kvr_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_kvr_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  LD r7,r6,#NSD_T_KVEPOCH
  CMP r7,r3
  JMP[NE] @nsd_kvr_stale
  LD r7,r6,#NSD_T_KVFENCE
  CMP r7,r0
  JMP[NE] @nsd_kvr_stale
  LD r7,r6,#NSD_T_KVSLAB
  ST r7,r4,0
  LD r7,r6,#NSD_T_KVBYTES
  ST r7,r4,1
  LD r7,r6,#NSD_T_KVNODE
  ST r7,r4,2
  MOVI r1,0
  RET
nsd_kvr_stale:
  MOVI r1,#NSD_STALE
  RET
nsd_kvr_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_kv_commit ctx,id,epoch -> 0 / NSD_STALE / NSD_BAD.
; The destination calls this after installing the slab generation.  Committing
; an already-committed generation is idempotent; any other epoch is stale.
nsched_kv_commit:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  ST r3,r14,10
  CMP r1,r0
  JMP[EQ] @nsd_kvc_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_kvc_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  ST r6,r14,11
  LD r7,r6,#NSD_T_KVEPOCH
  LD r3,r14,10
  CMP r7,r3
  JMP[NE] @nsd_kvc_stale
  LD r7,r6,#NSD_T_KVFENCE
  CMP r7,r0
  JMP[EQ] @nsd_kvc_ok
  CMP r7,r3
  JMP[NE] @nsd_kvc_stale
  LD r7,r6,#NSD_T_STATE
  MOVI r4,#NSD_FENCE
  CMP r7,r4
  JMP[NE] @nsd_kvc_bad
  LD r7,r6,#NSD_T_KVOWNER
  ST r7,r14,12
  LD r6,r14,8
  LD r6,r6,#NSD_C_CPUS
  CMP r7,r6
  JMP[GE] @nsd_kvc_stale
  ; start the new generation on the owner CPU, then publish the epoch
  LD r1,r14,8
  LD r2,r14,12
  CALL @nsd_lock
  LD r1,r14,11
  MOVI r3,#NSD_READY
  ST r3,r1,#NSD_T_STATE
  LD r3,r14,12
  ST r3,r1,#NSD_T_CPU
  LD r3,r1,#NSD_T_FLAGS
  LA r4,0xFFFFFFFD
  BOOL.8 r3,r3,r4
  ST r3,r1,#NSD_T_FLAGS
  LD r1,r14,8
  LD r2,r14,12
  LD r3,r14,9
  CALL @nsd_enqueue_locked
  LD r1,r14,11
  ST r0,r1,#NSD_T_KVFENCE
  LD r1,r14,8
  LD r2,r14,12
  CALL @nsd_unlock
  LD r1,r14,8
  LD r2,r14,12
  MOVI r3,#NSD_S_MIG_IN
  CALL @nsd_stat_cpu
  LD r1,r14,8
  LD r2,r14,12
  CALL @nsd_ipi
  LD r1,r14,8
  CALL @nsd_fence
  MOVI r1,0
  JMP @nsd_kvc_out
nsd_kvc_ok:
  MOVI r1,0
  JMP @nsd_kvc_out
nsd_kvc_stale:
  MOVI r1,#NSD_STALE
  JMP @nsd_kvc_out
nsd_kvc_bad:
  MOVI r1,#NSD_BAD
nsd_kvc_out:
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

; nsched_block ctx,id,key,epoch -> 0/3.
nsched_block:
  CMP r1,r0
  JMP[EQ] @nsd_blk_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_blk_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  ST r3,r6,#NSD_T_BLOCKKEY
  ST r4,r6,#NSD_T_BLOCKEPOCH
  MOVI r1,0
  RET
nsd_blk_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_frame ctx,id,base -> 0/3.
nsched_frame:
  CMP r1,r0
  JMP[EQ] @nsd_frm_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_frm_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  ST r3,r6,#NSD_T_FRAME
  MOVI r1,0
  RET
nsd_frm_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_block_result ctx,id,hit -> 0/3.  Packs hits/misses 16:16.
nsched_block_result:
  CMP r1,r0
  JMP[EQ] @nsd_bres_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_bres_bad
  MOVI r6,1
  CMP r3,r6
  JMP[GT] @nsd_bres_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  LD r7,r6,#NSD_T_BLOCKCTR
  CMP r3,r0
  JMP[EQ] @nsd_bres_miss
  LA r5,0x10000
  ADD r7,r7,r5
  JMP @nsd_bres_store
nsd_bres_miss:
  ADDI r7,r7,1
nsd_bres_store:
  ST r7,r6,#NSD_T_BLOCKCTR
  MOVI r1,0
  RET
nsd_bres_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_block_get ctx,id,out(4) -> 0/3.  out = key,epoch,frame,counters.
nsched_block_get:
  CMP r1,r0
  JMP[EQ] @nsd_bget_bad
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nsd_bget_bad
  LD r6,r1,#NSD_C_ARENA
  LD r7,r1,#NSD_C_STRIDE
  MUL r2,r2,r7
  ADD r6,r6,r2
  LD r7,r6,#NSD_T_BLOCKKEY
  ST r7,r3,0
  LD r7,r6,#NSD_T_BLOCKEPOCH
  ST r7,r3,1
  LD r7,r6,#NSD_T_FRAME
  ST r7,r3,2
  LD r7,r6,#NSD_T_BLOCKCTR
  ST r7,r3,3
  MOVI r1,0
  RET
nsd_bget_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_node_map ctx,base -> 0/3.  base is a cpus-word per-CPU node array.
nsched_node_map:
  CMP r1,r0
  JMP[EQ] @nsd_nm_bad
  ST r2,r1,#NSD_C_NODEMAP
  CMP r2,r0
  JMP[EQ] @nsd_nm_ok
  LD r3,r1,#NSD_C_CPUS
  MOVI r4,0
nsd_nm_zero:
  CMP r4,r3
  JMP[GE] @nsd_nm_ok
  ADD r5,r2,r4
  ST r0,r5,0
  ADDI r4,r4,1
  JMP @nsd_nm_zero
nsd_nm_ok:
  MOVI r1,0
  RET
nsd_nm_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_cpu_node ctx,cpu,node -> 0/3.
nsched_cpu_node:
  CMP r1,r0
  JMP[EQ] @nsd_cn_bad
  LD r4,r1,#NSD_C_CPUS
  CMP r2,r4
  JMP[GE] @nsd_cn_bad
  LD r5,r1,#NSD_C_NODEMAP
  CMP r5,r0
  JMP[EQ] @nsd_cn_bad
  ADD r5,r5,r2
  ST r3,r5,0
  MOVI r1,0
  RET
nsd_cn_bad:
  MOVI r1,#NSD_BAD
  RET

; nsched_push ctx,cpu,id -> 0/1/2/3.
nsched_push:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  ST r3,r14,10
  CMP r1,r0
  JMP[EQ] @nsd_push_bad
  LD r7,r1,#NSD_C_CPUS
  CMP r2,r7
  JMP[GE] @nsd_push_bad
  LD r7,r1,#NSD_C_CAP
  CMP r3,r7
  JMP[GE] @nsd_push_bad
  ADD r2,r3,r0
  CALL @nsd_rec
  ST r1,r14,11
  LD r7,r1,#NSD_T_MAGIC
  MOVI r8,#NSD_MAGIC
  CMP r7,r8
  JMP[NE] @nsd_push_bad
  LD r7,r1,#NSD_T_STATE
  CMP r7,r0
  JMP[NE] @nsd_push_busy
  LD r1,r14,11
  LD r2,r14,9
  CALL @nsd_aff_ok
  CMP r1,r0
  JMP[EQ] @nsd_push_aff
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_lock
  LD r1,r14,11
  LD r7,r14,9
  ST r7,r1,#NSD_T_CPU
  MOVI r7,#NSD_READY
  ST r7,r1,#NSD_T_STATE
  LD r1,r14,8
  LD r2,r14,9
  LD r3,r14,10
  CALL @nsd_enqueue_locked
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_unlock
  LD r1,r14,8
  LD r2,r14,9
  MOVI r3,#NSD_S_PUSH
  CALL @nsd_stat_cpu
  LD r1,r14,8
  MOVI r2,#NSD_C_PUSHES
  CALL @nsd_stat_global
  LD r1,r14,8
  CALL @nsd_fence
  MOVI r1,0
  JMP @nsd_push_out
nsd_push_aff:
  LD r1,r14,8
  MOVI r2,#NSD_C_AFFREJ
  CALL @nsd_stat_global
  MOVI r1,#NSD_AFF
  JMP @nsd_push_out
nsd_push_busy:
  MOVI r1,#NSD_BUSY
  JMP @nsd_push_out
nsd_push_bad:
  MOVI r1,#NSD_BAD
nsd_push_out:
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
; nsched_pop ctx,cpu -> id / NSD_CURBUSY / NSD_NONE / NSD_BAD.
nsched_pop:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  CMP r1,r0
  JMP[EQ] @nsd_pop_bad
  LD r7,r1,#NSD_C_CPUS
  CMP r2,r7
  JMP[GE] @nsd_pop_bad
  LD r1,r14,8
  CALL @nsd_nc
  ST r1,r14,10
  LD r3,r1,#NSD_NC_CUR
  CMP r3,r0
  JMP[NE] @nsd_pop_busy
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_lock
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_dequeue_locked
  ST r1,r14,11
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_unlock
  LD r3,r14,11
  MOVI r4,#NSD_NONE
  CMP r3,r4
  JMP[EQ] @nsd_pop_none
  LD r1,r14,8
  ADD r2,r3,r0
  CALL @nsd_rec
  ST r1,r14,12
  LD r3,r14,11
  ST r3,r1,#NSD_T_ID
  LD r3,r14,9
  ST r3,r1,#NSD_T_CPU
  MOVI r3,#NSD_RUN
  ST r3,r1,#NSD_T_STATE
  LD r3,r1,#NSD_T_QUANTUM
  ST r3,r1,#NSD_T_BUDGET
  LD r3,r14,11
  ADDI r3,r3,1
  LD r1,r14,10
  ST r3,r1,#NSD_NC_CUR
  LD r1,r14,8
  LD r2,r14,9
  MOVI r3,#NSD_S_POP
  CALL @nsd_stat_cpu
  LD r1,r14,8
  MOVI r2,#NSD_C_POPS
  CALL @nsd_stat_global
  LD r1,r14,8
  CALL @nsd_fence
  LD r1,r14,11
  JMP @nsd_pop_out
nsd_pop_busy:
  MOVI r1,#NSD_CURBUSY
  JMP @nsd_pop_out
nsd_pop_none:
  MOVI r1,#NSD_NONE
  JMP @nsd_pop_out
nsd_pop_bad:
  MOVI r1,#NSD_BAD
nsd_pop_out:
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
; nsched_preempt ctx,cpu -> id / NSD_NONE / NSD_BAD.
nsched_preempt:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  CMP r1,r0
  JMP[EQ] @nsd_pre_bad
  LD r7,r1,#NSD_C_CPUS
  CMP r2,r7
  JMP[GE] @nsd_pre_bad
  LD r1,r14,8
  CALL @nsd_nc
  ST r1,r14,10
  LD r3,r1,#NSD_NC_CUR
  CMP r3,r0
  JMP[EQ] @nsd_pre_none
  SUB r3,r3,r13
  ST r3,r14,11
  LD r1,r14,8
  ADD r2,r3,r0
  CALL @nsd_rec
  ST r1,r14,12
  LD r3,r1,#NSD_T_STATE
  MOVI r4,#NSD_RUN
  CMP r3,r4
  JMP[NE] @nsd_pre_none
  LD r1,r14,10
  ST r0,r1,#NSD_NC_CUR
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_lock
  LD r1,r14,12
  MOVI r3,#NSD_READY
  ST r3,r1,#NSD_T_STATE
  LD r1,r14,8
  LD r2,r14,9
  LD r3,r14,11
  CALL @nsd_enqueue_locked
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_unlock
  LD r1,r14,8
  LD r2,r14,9
  MOVI r3,#NSD_S_PREEMPT
  CALL @nsd_stat_cpu
  LD r1,r14,8
  MOVI r2,#NSD_C_PREEMPT
  CALL @nsd_stat_global
  LD r1,r14,10
  LD r2,r14,8
  LD r2,r2,#NSD_C_TICK
  ST r2,r1,#NC_PREEMPT
  LD r1,r14,8
  CALL @nsd_fence
  LD r1,r14,11
  JMP @nsd_pre_out
nsd_pre_none:
  MOVI r1,#NSD_NONE
  JMP @nsd_pre_out
nsd_pre_bad:
  MOVI r1,#NSD_BAD
nsd_pre_out:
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
; nsched_tick ctx,cpu -> 1 preempted / 0 accounted / 3 bad.
nsched_tick:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  CMP r1,r0
  JMP[EQ] @nsd_tick_bad
  LD r7,r1,#NSD_C_CPUS
  CMP r2,r7
  JMP[GE] @nsd_tick_bad
  ADDI r2,r1,#NSD_C_TICK
  MOVI r3,1
  CALL @nsd_fadd
  ADDI r1,r1,1
  ST r1,r14,10
  LD r1,r14,8
  LD r2,r14,9
  LD r1,r14,8
  CALL @nsd_nc
  ST r1,r14,11
  LD r3,r1,#NSD_NC_CUR
  CMP r3,r0
  JMP[EQ] @nsd_tick_zero
  SUB r3,r3,r13
  ST r3,r14,12
  LD r1,r14,8
  ADD r2,r3,r0
  CALL @nsd_rec
  ST r1,r14,13
  LD r1,r14,8
  LD r2,r14,9
  MOVI r3,#NSD_S_TICKS
  CALL @nsd_stat_cpu
  LD r1,r14,13
  LD r3,r1,#NSD_T_DEADLINE
  CMP r3,r0
  JMP[EQ] @nsd_tick_budget
  LD r4,r14,10
  CMP r4,r3
  JMP[LE] @nsd_tick_budget
  LD r3,r1,#NSD_T_FLAGS
  MOVI r4,1
  BOOL.8 r5,r3,r4
  CMP r5,r0
  JMP[NE] @nsd_tick_budget
  MOVI r4,1
  BOOL.14 r3,r3,r4
  ST r3,r1,#NSD_T_FLAGS
  LD r1,r14,8
  MOVI r2,#NSD_C_DEADLINE
  CALL @nsd_stat_global
  ; deadline-miss parking for an admitted call
  LD r3,r14,8
  LD r3,r3,#NSD_C_ADMIT
  CMP r3,r0
  JMP[EQ] @nsd_tick_budget
  LD r3,r14,13
  LD r4,r3,#NSD_T_ADMITSTATE
  CMP r4,r13
  JMP[NE] @nsd_tick_budget
  LD r5,r3,#NSD_T_ADMITCLASS
  LD r6,r3,#NSD_T_ADMITTICKS
  LD r1,r14,8
  LD r1,r1,#NSD_C_ADMIT
  ADD r7,r1,r5
  ADDI r7,r7,3
  LD r8,r7,0
  SUB r8,r8,r6
  CMP r8,r0
  JMP[GE] @nsd_tick_dlrel
  MOVI r8,0
nsd_tick_dlrel:
  ST r8,r7,0
  MOVI r4,2
  ST r4,r3,#NSD_T_ADMITSTATE
  MOVI r4,#NSD_PARK
  ST r4,r3,#NSD_T_STATE
  LD r1,r14,11
  ST r0,r1,#NSD_NC_CUR
  MOVI r1,1
  JMP @nsd_tick_out
nsd_tick_budget:
  LD r1,r14,13
  LD r3,r1,#NSD_T_BUDGET
  CMP r3,r0
  JMP[EQ] @nsd_tick_exhaust
  SUB r3,r3,r13
  ST r3,r1,#NSD_T_BUDGET
  CMP r3,r0
  JMP[NE] @nsd_tick_zero
nsd_tick_exhaust:
  LD r1,r14,8
  MOVI r2,#NSD_C_BUDGET
  CALL @nsd_stat_global
  LD r1,r14,11
  ST r0,r1,#NSD_NC_CUR
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_lock
  LD r1,r14,13
  MOVI r3,#NSD_READY
  ST r3,r1,#NSD_T_STATE
  LD r1,r14,8
  LD r2,r14,9
  LD r3,r14,12
  CALL @nsd_enqueue_locked
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_unlock
  LD r1,r14,8
  LD r2,r14,9
  MOVI r3,#NSD_S_PREEMPT
  CALL @nsd_stat_cpu
  LD r1,r14,8
  MOVI r2,#NSD_C_PREEMPT
  CALL @nsd_stat_global
  LD r1,r14,11
  LD r2,r14,10
  ST r2,r1,#NC_PREEMPT
  LD r1,r14,8
  CALL @nsd_fence
  MOVI r1,1
  JMP @nsd_tick_out
nsd_tick_zero:
  MOVI r1,0
  JMP @nsd_tick_out
nsd_tick_bad:
  MOVI r1,#NSD_BAD
nsd_tick_out:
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
; nsched_migrate_request ctx,id,to -> 0/1/2/3.
nsched_migrate_request:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  ST r3,r14,10
  CMP r1,r0
  JMP[EQ] @nsd_mr_bad
  LD r7,r1,#NSD_C_CPUS
  CMP r3,r7
  JMP[GE] @nsd_mr_bad
  LD r7,r1,#NSD_C_CAP
  CMP r2,r7
  JMP[GE] @nsd_mr_bad
  CALL @nsd_rec
  ST r1,r14,11
  LD r3,r1,#NSD_T_MAGIC
  MOVI r4,#NSD_MAGIC
  CMP r3,r4
  JMP[NE] @nsd_mr_bad
  LD r3,r1,#NSD_T_STATE
  CMP r3,r0
  JMP[EQ] @nsd_mr_bad
  MOVI r4,#NSD_DONE
  CMP r3,r4
  JMP[EQ] @nsd_mr_bad
  LD r3,r1,#NSD_T_CPU
  LD r4,r14,10
  CMP r3,r4
  JMP[EQ] @nsd_mr_busy
  LD r1,r14,11
  LD r2,r14,10
  CALL @nsd_aff_ok
  CMP r1,r0
  JMP[EQ] @nsd_mr_aff
  LD r1,r14,11
  LD r3,r1,#NSD_T_FLAGS
  MOVI r4,#NSD_F_MIGRATE
  BOOL.14 r3,r3,r4
  ST r3,r1,#NSD_T_FLAGS
  LD r3,r14,10
  ST r3,r1,#NSD_T_MIGTO
  LD r1,r14,8
  MOVI r2,#NSD_C_MIGREQ
  CALL @nsd_stat_global
  MOVI r1,0
  JMP @nsd_mr_out
nsd_mr_aff:
  LD r1,r14,8
  MOVI r2,#NSD_C_AFFREJ
  CALL @nsd_stat_global
  MOVI r1,#NSD_AFF
  JMP @nsd_mr_out
nsd_mr_busy:
  MOVI r1,#NSD_BUSY
  JMP @nsd_mr_out
nsd_mr_bad:
  MOVI r1,#NSD_BAD
nsd_mr_out:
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
; nsched_migrate ctx,id,from,to -> 0/1/2/3/4.
; A task with KV bytes is drained and parked in NSD_FENCE; nsched_kv_commit
; starts it on the destination after installing its new KV epoch.
nsched_migrate:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  ST r3,r14,10
  ST r4,r14,11
  CMP r1,r0
  JMP[EQ] @nsd_mig_bad
  LD r7,r1,#NSD_C_CPUS
  CMP r3,r7
  JMP[GE] @nsd_mig_bad
  CMP r4,r7
  JMP[GE] @nsd_mig_bad
  LD r7,r1,#NSD_C_CAP
  CMP r2,r7
  JMP[GE] @nsd_mig_bad
  LD r3,r14,10
  LD r4,r14,11
  CMP r3,r4
  JMP[EQ] @nsd_mig_ok_zero
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_rec
  ST r1,r14,12
  LD r3,r1,#NSD_T_MAGIC
  MOVI r4,#NSD_MAGIC
  CMP r3,r4
  JMP[NE] @nsd_mig_bad
  LD r3,r1,#NSD_T_STATE
  CMP r3,r0
  JMP[EQ] @nsd_mig_busy
  MOVI r4,#NSD_DONE
  CMP r3,r4
  JMP[EQ] @nsd_mig_busy
  LD r4,r1,#NSD_T_CPU
  LD r5,r14,10
  CMP r4,r5
  JMP[NE] @nsd_mig_noent
  LD r1,r14,12
  LD r2,r14,11
  CALL @nsd_aff_ok
  CMP r1,r0
  JMP[EQ] @nsd_mig_aff
  ; KV tasks: retarget the slab node, bump the KV epoch and park the task
  ; until the destination commits.  A pending fence blocks another migrate.
  MOVI r3,0
  ST r3,r14,16
  LD r1,r14,12
  LD r3,r1,#NSD_T_KVBYTES
  CMP r3,r0
  JMP[EQ] @nsd_mig_kv_done
  LD r3,r1,#NSD_T_KVFENCE
  CMP r3,r0
  JMP[NE] @nsd_mig_busy
  LD r3,r1,#NSD_T_KVNODE
  LD r4,r14,8
  LD r5,r4,#NSD_C_NODEMAP
  CMP r5,r0
  JMP[EQ] @nsd_mig_kv_node
  LD r4,r14,11
  ADD r5,r5,r4
  LD r3,r5,0
  ST r3,r1,#NSD_T_KVNODE
nsd_mig_kv_node:
  LD r3,r1,#NSD_T_KVEPOCH
  ADD r3,r3,r13
  ST r3,r1,#NSD_T_KVEPOCH
  LD r4,r14,11
  ST r4,r1,#NSD_T_KVOWNER
  ST r3,r1,#NSD_T_KVFENCE
  MOVI r3,1
  ST r3,r14,16
nsd_mig_kv_done:
  LD r1,r14,12
  LD r3,r1,#NSD_T_STATE
  MOVI r4,#NSD_READY
  CMP r3,r4
  JMP[EQ] @nsd_mig_dequeue
  LD r1,r14,8
  LD r2,r14,10
  LD r1,r14,8
  CALL @nsd_nc
  ST r1,r14,14
  LD r3,r1,#NSD_NC_CUR
  LD r4,r14,9
  ADDI r4,r4,1
  CMP r3,r4
  JMP[NE] @nsd_mig_noent
  ST r0,r1,#NSD_NC_CUR
  JMP @nsd_mig_insert
nsd_mig_dequeue:
  LD r1,r14,8
  LD r2,r14,10
  CALL @nsd_lock
  LD r1,r14,8
  LD r2,r14,10
  LD r3,r14,9
  CALL @nsd_remove_locked
  ST r1,r14,15
  LD r1,r14,8
  LD r2,r14,10
  CALL @nsd_unlock
  LD r3,r14,15
  CMP r3,r0
  JMP[NE] @nsd_mig_noent
nsd_mig_insert:
  LD r3,r14,16
  CMP r3,r0
  JMP[NE] @nsd_mig_park
  LD r1,r14,8
  LD r2,r14,11
  CALL @nsd_lock
  LD r1,r14,12
  MOVI r3,#NSD_READY
  ST r3,r1,#NSD_T_STATE
  LD r3,r14,11
  ST r3,r1,#NSD_T_CPU
  LD r3,r1,#NSD_T_FLAGS
  LA r4,0xFFFFFFFD
  BOOL.8 r3,r3,r4
  ST r3,r1,#NSD_T_FLAGS
  LD r3,r14,11
  ST r3,r1,#NSD_T_MIGTO
  LD r1,r14,8
  LD r2,r14,11
  LD r3,r14,9
  CALL @nsd_enqueue_locked
  LD r1,r14,8
  LD r2,r14,11
  CALL @nsd_unlock
  LD r1,r14,8
  LD r2,r14,8
  ADDI r2,r2,#NSD_C_EPOCH
  MOVI r3,1
  CALL @nsd_fadd
  ADDI r1,r1,1
  LD r3,r14,12
  ST r1,r3,#NSD_T_EPOCH
  LD r1,r14,8
  LD r2,r14,10
  MOVI r3,#NSD_S_MIG_OUT
  CALL @nsd_stat_cpu
  LD r1,r14,8
  LD r2,r14,11
  MOVI r3,#NSD_S_MIG_IN
  CALL @nsd_stat_cpu
  LD r1,r14,8
  MOVI r2,#NSD_C_MIGS
  CALL @nsd_stat_global
  LD r1,r14,8
  LD r2,r14,11
  CALL @nsd_ipi
  LD r1,r14,8
  CALL @nsd_fence
  MOVI r1,0
  JMP @nsd_mig_out
nsd_mig_park:
  LD r1,r14,12
  MOVI r3,#NSD_FENCE
  ST r3,r1,#NSD_T_STATE
  LD r3,r14,11
  ST r3,r1,#NSD_T_CPU
  ST r3,r1,#NSD_T_MIGTO
  LD r1,r14,8
  LD r2,r14,8
  ADDI r2,r2,#NSD_C_EPOCH
  MOVI r3,1
  CALL @nsd_fadd
  ADDI r1,r1,1
  LD r3,r14,12
  ST r1,r3,#NSD_T_EPOCH
  LD r1,r14,8
  LD r2,r14,10
  MOVI r3,#NSD_S_MIG_OUT
  CALL @nsd_stat_cpu
  LD r1,r14,8
  MOVI r2,#NSD_C_MIGS
  CALL @nsd_stat_global
  LD r1,r14,8
  MOVI r2,#NSD_C_KVMIGS
  CALL @nsd_stat_global
  LD r1,r14,8
  CALL @nsd_fence
  MOVI r1,0
  JMP @nsd_mig_out
nsd_mig_ok_zero:
  MOVI r1,0
  JMP @nsd_mig_out
nsd_mig_aff:
  LD r1,r14,8
  MOVI r2,#NSD_C_AFFREJ
  CALL @nsd_stat_global
  MOVI r1,#NSD_AFF
  JMP @nsd_mig_out
nsd_mig_busy:
  MOVI r1,#NSD_BUSY
  JMP @nsd_mig_out
nsd_mig_noent:
  MOVI r1,#NSD_NOENT
  JMP @nsd_mig_out
nsd_mig_bad:
  MOVI r1,#NSD_BAD
nsd_mig_out:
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

; nsd_steal_node ctx,thief,mode,target -> id / NSD_NONE; r2=victim / NSD_NONE.
; Scans all victim queues for an affinity-compatible task whose KV node equals
; target.  mode 1 also requires positive deadline slack (deadline=0 means no
; deadline); mode 2 accepts any slack.  The task is removed from the victim
; queue under its lock; the caller inserts it on the thief.
nsd_steal_node:
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  ST r3,r14,3
  ST r4,r14,4
  ST r5,r14,12
  LD r5,r1,#NSD_C_TICK
  ST r5,r14,5
  MOVI r6,1
  ST r6,r14,6
sn_victim:
  LD r6,r14,6
  LD r1,r14,1
  LD r7,r1,#NSD_C_CPUS
  CMP r6,r7
  JMP[GE] @sn_none
  LD r8,r14,2
  ADD r7,r8,r6
  LD r9,r1,#NSD_C_CPUS
  CMP r7,r9
  JMP[LT] @sn_v_ok
  SUB r7,r7,r9
sn_v_ok:
  CMP r7,r8
  JMP[EQ] @sn_next
  ST r7,r14,7
  LD r1,r14,1
  ADD r2,r7,r0
  CALL @nsd_lock
  LD r1,r14,1
  ADD r2,r7,r0
  CALL @nsd_nc
  ST r1,r14,11
  LD r3,r1,#NC_QHEAD
  ST r3,r14,10
sn_walk:
  LD r3,r14,10
  CMP r3,r0
  JMP[EQ] @sn_unlock_next
  SUB r4,r3,r13
  ST r4,r14,8
  LD r1,r14,1
  ADD r2,r4,r0
  CALL @nsd_rec
  ST r1,r14,9
  LD r1,r14,9
  LD r2,r14,2
  CALL @nsd_aff_ok
  CMP r1,r0
  JMP[EQ] @sn_walk_next
  LD r3,r14,9
  LD r3,r3,#NSD_T_KVNODE
  LD r4,r14,4
  CMP r3,r4
  JMP[NE] @sn_walk_next
  ; remote PMEM KV is not stolen: keep the cold slab on its home node
  LD r3,r14,9
  LD r3,r3,#NSD_T_KVFLAGS
  MOVI r4,3
  BOOL.8 r3,r3,r4
  MOVI r4,2
  CMP r3,r4
  JMP[NE] @sn_tier_ok
  LD r3,r14,4
  LD r4,r14,12
  CMP r3,r4
  JMP[NE] @sn_walk_next
sn_tier_ok:
  ; a moving KV generation is never stolen
  LD r3,r14,9
  LD r3,r3,#NSD_T_KVFENCE
  CMP r3,r0
  JMP[NE] @sn_walk_next
  ; Hysteresis: while the victim's running task is early in its quantum,
  ; skip non-urgent tasks.  A deadline within NSD_URGENT_TICKS overrides.
  LD r1,r14,11
  LD r3,r1,#NSD_NC_CUR
  CMP r3,r0
  JMP[EQ] @sn_hot_ok
  SUB r4,r3,r13
  LD r1,r14,1
  ADD r2,r4,r0
  CALL @nsd_rec
  LD r3,r1,#NSD_T_QUANTUM
  LD r4,r1,#NSD_T_BUDGET
  SUB r5,r3,r4
  MOVI r6,#NSD_HOT_TICKS
  CMP r5,r6
  JMP[GE] @sn_hot_ok
  LD r3,r14,9
  LD r3,r3,#NSD_T_DEADLINE
  CMP r3,r0
  JMP[EQ] @sn_walk_next
  LD r4,r14,5
  ADDI r4,r4,#NSD_URGENT_TICKS
  CMP r3,r4
  JMP[GT] @sn_walk_next
sn_hot_ok:
  LD r3,r14,3
  MOVI r4,1
  CMP r3,r4
  JMP[NE] @sn_found
  LD r3,r14,9
  LD r3,r3,#NSD_T_DEADLINE
  CMP r3,r0
  JMP[EQ] @sn_found
  LD r4,r14,5
  CMP r3,r4
  JMP[LE] @sn_walk_next
sn_found:
  LD r1,r14,1
  LD r2,r14,7
  LD r3,r14,8
  CALL @nsd_remove_locked
  LD r1,r14,1
  LD r2,r14,7
  CALL @nsd_unlock
  LD r1,r14,1
  LD r3,r1,#NSD_C_KVSTEALS
  ADD r3,r3,r13
  ST r3,r1,#NSD_C_KVSTEALS
  LD r1,r14,8
  LD r2,r14,7
  JMP @sn_out
sn_walk_next:
  LD r3,r14,9
  LD r3,r3,#NSD_T_NEXT
  ST r3,r14,10
  JMP @sn_walk
sn_unlock_next:
  LD r1,r14,1
  LD r2,r14,7
  CALL @nsd_unlock
sn_next:
  LD r6,r14,6
  ADD r6,r6,r13
  ST r6,r14,6
  JMP @sn_victim
sn_none:
  MOVI r1,#NSD_NONE
  MOVI r2,#NSD_NONE
sn_out:
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nsched_steal ctx,cpu -> id / NSD_NONE / NSD_BAD.  The thief must be empty.
; With a node map it first steals a same-node task with deadline slack, then
; any same-node task.  With a distance matrix it scans every reachable node
; and never blind-FIFOs a task from an excludable node; without a distance
; matrix it falls back to the legacy FIFO head.
nsched_steal:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  CMP r1,r0
  JMP[EQ] @nsd_st_bad
  LD r7,r1,#NSD_C_CPUS
  CMP r2,r7
  JMP[GE] @nsd_st_bad
  LD r1,r14,8
  CALL @nsd_nc
  LD r3,r1,#NC_QCOUNT
  CMP r3,r0
  JMP[NE] @nsd_st_none
  ; Node-aware scan only when a node map is configured; otherwise the legacy
  ; FIFO head steal is preserved exactly.
  LD r1,r14,8
  LD r3,r1,#NSD_C_NODEMAP
  CMP r3,r0
  JMP[EQ] @nsd_st_legacy
  ; thief node from the map
  LD r1,r14,8
  LD r2,r14,9
  LD r3,r1,#NSD_C_NODEMAP
  ADD r3,r3,r2
  LD r3,r3,0
  ST r3,r14,16
  ; local node, pass 1 (positive deadline slack) then pass 2 (any slack)
  LD r1,r14,8
  LD r2,r14,9
  MOVI r3,1
  LD r4,r14,16
  LD r5,r14,16
  CALL @nsd_steal_node
  MOVI r4,#NSD_NONE
  CMP r1,r4
  JMP[NE] @nsd_st_scanned
  LD r1,r14,8
  LD r2,r14,9
  MOVI r3,2
  LD r4,r14,16
  LD r5,r14,16
  CALL @nsd_steal_node
  MOVI r4,#NSD_NONE
  CMP r1,r4
  JMP[NE] @nsd_st_scanned

  ; Optional SLIT distance order.  Pass 1 visits every reachable node from
  ; nearest to farthest (ties by lowest node id) and takes a task with slack;
  ; only then does pass 2 revisit the same order for expired tasks.  State is
  ; kept in slots 16..23: caller slots above 23 are inside callee frames.
  LD r1,r14,8
  LD r3,r1,#NSD_C_DISTMAP
  CMP r3,r0
  JMP[EQ] @nsd_st_legacy
  LD r3,r1,#NSD_C_NODES
  CMP r3,r0
  JMP[EQ] @nsd_st_legacy
  LD r4,r14,16
  CMP r4,r3
  JMP[GE] @nsd_st_legacy
  MOVI r3,1
  ST r3,r14,19
nsd_st_mode:
  MOVI r3,0
  ST r3,r14,17
  ST r3,r14,18
nsd_st_rank:
  ; row = dist + thief_node * node_count
  LD r1,r14,8
  LD r4,r1,#NSD_C_DISTMAP
  LD r3,r1,#NSD_C_NODES
  LD r5,r14,16
  MUL r5,r5,r3
  ADD r8,r4,r5
  MOVI r3,#NSD_NONE
  ST r3,r14,21
  MOVI r3,255
  ST r3,r14,20
  MOVI r7,0
nsd_st_cand:
  LD r3,r1,#NSD_C_NODES
  CMP r7,r3
  JMP[GE] @nsd_st_rank_done
  ADD r5,r8,r7
  LD r5,r5,0
  MOVI r6,10
  CMP r5,r6
  JMP[LT] @nsd_st_cand_next
  MOVI r6,254
  CMP r5,r6
  JMP[GT] @nsd_st_cand_next
  LD r6,r14,16
  CMP r7,r6
  JMP[EQ] @nsd_st_cand_next
  LD r6,r14,17
  CMP r5,r6
  JMP[LT] @nsd_st_cand_next
  JMP[GT] @nsd_st_cand_ord
  LD r6,r14,18
  CMP r7,r6
  JMP[LE] @nsd_st_cand_next
nsd_st_cand_ord:
  LD r6,r14,20
  CMP r5,r6
  JMP[LT] @nsd_st_cand_best
  JMP[GT] @nsd_st_cand_next
  LD r6,r14,21
  CMP r7,r6
  JMP[GE] @nsd_st_cand_next
nsd_st_cand_best:
  ST r5,r14,20
  ST r7,r14,21
nsd_st_cand_next:
  ADD r7,r7,r13
  JMP @nsd_st_cand
nsd_st_rank_done:
  LD r3,r14,21
  MOVI r4,#NSD_NONE
  CMP r3,r4
  JMP[EQ] @nsd_st_mode_done
  LD r3,r14,20
  ST r3,r14,17
  LD r3,r14,21
  ST r3,r14,18
  LD r1,r14,8
  LD r2,r14,9
  LD r3,r14,19
  LD r4,r14,21
  LD r5,r14,16
  CALL @nsd_steal_node
  MOVI r4,#NSD_NONE
  CMP r1,r4
  JMP[NE] @nsd_st_scanned
  JMP @nsd_st_rank
nsd_st_mode_done:
  LD r3,r14,19
  MOVI r4,1
  CMP r3,r4
  JMP[NE] @nsd_st_none
  MOVI r3,2
  ST r3,r14,19
  JMP @nsd_st_mode

nsd_st_legacy:
  MOVI r3,1
  ST r3,r14,10
nsd_st_loop:
  LD r3,r14,10
  LD r4,r14,8
  LD r4,r4,#NSD_C_CPUS
  CMP r3,r4
  JMP[GE] @nsd_st_none
  LD r4,r14,9
  ADD r5,r4,r3
  LD r6,r14,8
  LD r6,r6,#NSD_C_CPUS
  CMP r5,r6
  JMP[LT] @nsd_st_victim
  SUB r5,r5,r6
nsd_st_victim:
  ST r5,r14,11
  LD r1,r14,8
  ADD r2,r5,r0
  CALL @nsd_nc
  ST r1,r14,12
  LD r3,r1,#NC_QCOUNT
  CMP r3,r0
  JMP[EQ] @nsd_st_next
  LD r3,r1,#NC_QHEAD
  CMP r3,r0
  JMP[EQ] @nsd_st_next
  SUB r3,r3,r13
  ST r3,r14,13
  LD r1,r14,8
  ADD r2,r3,r0
  CALL @nsd_rec
  ST r1,r14,14
  LD r1,r14,14
  LD r2,r14,9
  CALL @nsd_aff_ok
  CMP r1,r0
  JMP[NE] @nsd_st_take
  LD r1,r14,8
  MOVI r2,#NSD_C_AFFREJ
  CALL @nsd_stat_global
  JMP @nsd_st_next
nsd_st_take:
  LD r1,r14,8
  LD r2,r14,11
  CALL @nsd_lock
  LD r1,r14,12
  LD r3,r1,#NC_QCOUNT
  CMP r3,r0
  JMP[EQ] @nsd_st_unlock_next
  LD r1,r14,8
  LD r2,r14,11
  CALL @nsd_dequeue_locked
  ST r1,r14,15
  LD r1,r14,8
  LD r2,r14,11
  CALL @nsd_unlock
  LD r3,r14,15
  MOVI r4,#NSD_NONE
  CMP r3,r4
  JMP[EQ] @nsd_st_next
  LD r1,r14,8
  ADD r2,r3,r0
  CALL @nsd_rec
  ST r1,r14,14
  LD r1,r14,14
  LD r2,r14,9
  CALL @nsd_aff_ok
  CMP r1,r0
  JMP[NE] @nsd_st_insert
  LD r1,r14,8
  LD r2,r14,11
  CALL @nsd_lock
  LD r1,r14,8
  LD r2,r14,11
  LD r3,r14,15
  CALL @nsd_push_head_locked
  LD r1,r14,8
  LD r2,r14,11
  CALL @nsd_unlock
  LD r1,r14,8
  MOVI r2,#NSD_C_AFFREJ
  CALL @nsd_stat_global
  JMP @nsd_st_next
nsd_st_scanned:
  ST r1,r14,15
  ST r2,r14,11
  LD r1,r14,8
  LD r2,r14,15
  CALL @nsd_rec
  ST r1,r14,14
  JMP @nsd_st_insert
nsd_st_insert:
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_lock
  LD r1,r14,14
  MOVI r3,#NSD_READY
  ST r3,r1,#NSD_T_STATE
  LD r3,r14,9
  ST r3,r1,#NSD_T_CPU
  LD r1,r14,8
  LD r2,r14,9
  LD r3,r14,15
  CALL @nsd_enqueue_locked
  LD r1,r14,8
  LD r2,r14,9
  CALL @nsd_unlock
  LD r1,r14,8
  LD r2,r14,9
  MOVI r3,#NSD_S_STEAL_IN
  CALL @nsd_stat_cpu
  LD r1,r14,8
  LD r2,r14,11
  MOVI r3,#NSD_S_STEAL_OUT
  CALL @nsd_stat_cpu
  LD r1,r14,8
  MOVI r2,#NSD_C_STEALS
  CALL @nsd_stat_global
  LD r1,r14,8
  CALL @nsd_fence
  LD r1,r14,15
  JMP @nsd_st_out
nsd_st_unlock_next:
  LD r1,r14,8
  LD r2,r14,11
  CALL @nsd_unlock
nsd_st_next:
  LD r3,r14,10
  ADDI r3,r3,1
  ST r3,r14,10
  JMP @nsd_st_loop
nsd_st_none:
  MOVI r1,#NSD_NONE
  JMP @nsd_st_out
nsd_st_bad:
  MOVI r1,#NSD_BAD
nsd_st_out:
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
; nsched_peek ctx,cpu -> head id / NSD_NONE / NSD_BAD.
nsched_peek:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r1,r14,1
  ST r2,r14,2
  CMP r1,r0
  JMP[EQ] @nsd_pk_bad
  LD r3,r1,#NSD_C_CPUS
  CMP r2,r3
  JMP[GE] @nsd_pk_bad
  LD r1,r14,1
  CALL @nsd_nc
  LD r3,r1,#NC_QHEAD
  CMP r3,r0
  JMP[EQ] @nsd_pk_none
  SUB r1,r3,r13
  JMP @nsd_pk_out
nsd_pk_none:
  MOVI r1,#NSD_NONE
  JMP @nsd_pk_out
nsd_pk_bad:
  MOVI r1,#NSD_BAD
nsd_pk_out:
  ADDI r14,r14,#NSD_FRAME_NEG
  LD r15,r14,0
  RET

; nsched_current ctx,cpu -> id / NSD_NONE / NSD_BAD.
nsched_current:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r1,r14,1
  ST r2,r14,2
  CMP r1,r0
  JMP[EQ] @nsd_cur_bad
  LD r3,r1,#NSD_C_CPUS
  CMP r2,r3
  JMP[GE] @nsd_cur_bad
  LD r1,r14,1
  CALL @nsd_nc
  LD r3,r1,#NSD_NC_CUR
  CMP r3,r0
  JMP[EQ] @nsd_cur_none
  SUB r1,r3,r13
  JMP @nsd_cur_out
nsd_cur_none:
  MOVI r1,#NSD_NONE
  JMP @nsd_cur_out
nsd_cur_bad:
  MOVI r1,#NSD_BAD
nsd_cur_out:
  ADDI r14,r14,#NSD_FRAME_NEG
  LD r15,r14,0
  RET

; nsched_qlen ctx,cpu -> count / NSD_BAD.
nsched_qlen:
  CMP r1,r0
  JMP[EQ] @nsd_ql_bad
  LD r3,r1,#NSD_C_CPUS
  CMP r2,r3
  JMP[GE] @nsd_ql_bad
  ST r15,r14,0
  ADDI r14,r14,#NSD_SFRAME
  ST r1,r14,1
  ST r2,r14,2
  LD r1,r14,1
  CALL @nsd_nc
  LD r1,r1,#NC_QCOUNT
  ADDI r14,r14,#NSD_SFRAME_NEG
  LD r15,r14,0
  RET
nsd_ql_bad:
  MOVI r1,#NSD_BAD
  RET

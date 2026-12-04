# F2 — pure-NaN per-CPU NanCore scheduler

Status: **implemented and gated** (`tools/nansched_mp_gate.sh` emits exactly
`O` for 2-CPU and 4-CPU simulations).  This is the policy layer, not a claim
that the AP trap/IPI path is already wired; that belongs to F1/F4.

## File-name note (important)

`src/lib/nansched.nas`, `src/tests/nansched_test.nas` and
`tools/nansched_gate.sh` already exist for the production single-core nan0s
kernel scheduler.  They were not overwritten.  The F2 layer is a separate
self-contained module imported at the end of `src/lib/nansched.nas`, and the
F2 proof uses `_mp` names so both schedulers keep their gates:

| requested name | existing owner | F2 file |
|---|---|---|
| `src/lib/nansched.nas` | kernel process scheduler | imports `src/lib/nansched_mp.nas` at EOF |
| `src/tests/nansched_test.nas` | kernel scheduler transcript test | `src/tests/nansched_mp_test.nas` |
| `tools/nansched_gate.sh` | kernel scheduler gate | `tools/nansched_mp_gate.sh` |

## Files

| file | role |
|---|---|
| `src/lib/nansched.nas` | kernel scheduler; one additive `.include "nansched_mp.nas"` at EOF |
| `src/lib/nansched_mp.nas` | per-CPU FIFO, steal, affinity, migration, budget/deadline, stats |
| `src/lib/nansched_nansmp.nas` | binds the scheduler ops table to real `nsp_*` |
| `src/tests/nansched_mp_test.nas` | 2-CPU and 4-CPU proof image (`TEST_CPUS`) |
| `tools/nansched_mp_gate.sh` | exact `O` gate using `tools/nmk.awk` + `nan_cli` |

No C was added.  `nancore.nas` and `nansmp.nas` were not modified.

## Record and queue layout

The per-CPU run queue lives in the existing 64-word NanCore record:

```
NC_QHEAD  (+14)  encoded task id + 1, 0 empty
NC_QTAIL  (+15)  encoded tail
NC_QCOUNT (+27)  runnable count
word +32         current task id + 1, 0 none   (scheduler extension)
word +33         queue lock word                (scheduler extension)
```

Words 0..31 keep the NanCore meaning from `src/lib/nancore.nas`; F2 only owns
32/33 and the three queue fields.  A task link is the task record's `next`
word, encoded `id+1`.

The caller supplies the arena.  A 16-word task record contains state, current
CPU, home CPU, 32-bit affinity mask, remaining budget, deadline, next link, id,
flags (deadline miss / migration pending), migration target, migration epoch,
magic `0x4E53`, quantum and four payload words.  The context contains CPU and
arena geometry, the ops table pointer, tick/epoch, global counters, and eight
stats words per CPU.

## API

```
nsched_init(ctx,cpus,arena,stride,capacity,ops)
nsched_task_add(ctx,id,home,affinity,budget,deadline)
nsched_push(ctx,cpu,id)
nsched_pop(ctx,cpu)
nsched_steal(ctx,cpu)
nsched_preempt(ctx,cpu)
nsched_tick(ctx,cpu)
nsched_migrate(ctx,id,from,to)
nsched_migrate_request(ctx,id,to)
nsched_affinity(ctx,id,mask)
nsched_budget(ctx,id,value)
nsched_deadline(ctx,id,value)
nsched_peek(ctx,cpu) / nsched_current(ctx,cpu) / nsched_qlen(ctx,cpu)
```

`pop` refuses to orphan a running task (`0xFFFE`), `steal` only runs when the
thief queue is empty, and affinity is checked on push, steal, migration and
affinity narrowing.  A deadline miss is recorded once per task (flag bit 0);
a budget-exhausted tick requeues the task at the tail.  `pop` refills the
remaining budget from the task quantum.

## Atomics and real nansmp binding

Policy code never embeds a host call.  Queue locks and counters go through a
six-word ops table:

```
cas / fetch_add / fence / trylock / unlock / ipi
```

`nsched_bind_nansmp(ctx)` fills it with `nsp_cas`, `nsp_fetch_add`,
`nsp_fence`, `nsp_trylock`, `nsp_unlock` and `nsp_ipi`.  The test image includes
the adapter, executes the binding, compares all six pointers with the assembled
symbols, then restores a single-thread shim with the same value semantics.  The
gate therefore proves both the nansmp wiring and the policy; it does not claim
that APs executed the atomics yet.  The actual AP execution is F1/F4.

The gate runs `nan_cli --mem 64`: the NanCore table starts at guest word
`0x400000` (16 MiB of words), so a 16 MiB guest wraps that address.  The 64 MiB
window makes the table real.

## Proof (2 CPUs)

`TEST_CPUS=2` performs:

1. FIFO `push 0, push 1, pop 0, preempt, pop 1, preempt`;
2. steal task 0 from CPU0 into empty CPU1;
3. two affinity rejections followed by legal pushes;
4. migration request, then `migrate 3 CPU0->CPU1` (source queue removal is the
   non-head scan path);
5. FIFO drain of CPU1 (`0,4,3`) with preemptions;
6. seven ticks exhausting task 1's quantum, then a deadline miss and budget
   exhaustion for task 3 on CPU1.

Exact final values checked by the image at the stats checkpoint:

| counter | value |
|---|---|
| pushes / pops | 4 / 7 |
| steals / migrations | 1 / 1 |
| affinity rejects | 2 |
| budget exhausts / deadline misses | 2 / 1 |
| preemptions / IPIs | 7 / 1 |
| migration requests / epoch | 1 / 1 |
| global tick | 9 |

Per-CPU stats `(push,pop,steal_in,steal_out,mig_in,mig_out,preempt,ticks)`:

```
CPU0 = (3,3,0,1,0,1,3,7)   queue [1]
CPU1 = (1,4,1,0,1,0,4,2)   queue [0,4,3]
```

Both currents are none; task 1 and task 3 have budget 0, task 3 has the
deadline flag and migration epoch 1.  A final smoke step pops task 1 (running
on CPU0) and migrates the live task to CPU1; the image checks that CPU0's
current is cleared, CPU0's queue is empty and CPU1's queue grew to four.

## Proof (4 CPUs)

`TEST_CPUS=4` adds CPU2/CPU3, exercises the same FIFO/steal/affinity patterns,
migrates task 3 from CPU0 to CPU3, runs a two-quantum task with deadline 1 on
CPU2, and narrows a ready task's affinity while rejecting a narrowing that
would strand the current CPU.

| counter | value |
|---|---|
| pushes / pops | 5 / 6 |
| steals / migrations | 1 / 1 |
| affinity rejects | 2 |
| budget exhausts / deadline misses | 1 / 1 |
| preemptions / IPIs | 5 / 1 |
| epoch / global tick | 1 / 2 |

Per-CPU stats:

```
CPU0 = (3,2,0,1,0,1,2,0)   queue [1]
CPU1 = (0,1,1,0,0,0,1,0)   queue [0]
CPU2 = (1,1,0,0,0,0,1,2)   queue [5]
CPU3 = (1,2,0,0,1,0,1,0)   queue [4], current task 3
```

The image also checks task 5 budget 0, deadline flag set, affinity narrowed to
7, and task 3 epoch 1.

## Gate transcript

```
$ sh tools/nansched_mp_gate.sh
O
```

The gate captures exactly one byte (`0x4F`): no trailing text, no C harness.  It also
requires `nmk check: 0 mismatches`, an image smaller than the test stack, the
named scheduler symbols, the NanCore queue fields, and the `nsp_*` references
in the binding.

## Regression gates re-run

```
nansched: PASS (1024-slot nanproc, 32 priority queues, timer preemption,
  yield/exit/spawn/wait/kill/sleep; SVC 4..8 NPAF + process SVCs on
  C oracle == x86_64 S1)
nansched_stress: PASS (1024-slot nanproc, 512 live processes, ...)
nixjobs_gate: PASS (image 47949 words, steps 40000000)
nan0s_gui64_sched: PASS (raw-NaN16 boot kernel, PID 1 desktop, PID 2 NANIX shell)
nansmp: PASS (-smp 2 ... ) / PASS (-smp 4 ...)
nancore_scale: PASS (4096 records, bounds, online bitmap)
```

`nancore.nas` and `nansmp.nas` are untouched; those two gates were run as a
safety check because F2 mirrors their field offsets and consumes their ABI.

## Honest limits

- The 2/4-CPU proof is single-thread deterministic simulation.  It proves the
  FIFO/steal/migration/accounting state machine and the nansmp binding table,
  not cross-AP memory reordering.  Real AP execution needs F1's trap frames and
  F4's IPI wakeups.
- Affinity is a 32-bit mask in this slice.  The 4096-core target needs the
  affinity bitmap extension in F4.
- The kernel process scheduler and this per-CPU layer are not yet connected;
  `nsch_*` still owns the nanproc/TCP slots and `nsched_*` is the substrate
  policy below it.  The integration point is the per-CPU current/trap-frame
  pair once F1 lands.

## Frontier capability ideas

1. **Symbiotic agent scheduling.**  Give planner, tool and verifier roles
   different budget classes and keep a role's KV shard on its home NUMA node.
   Work stealing then balances cache/KV locality rather than only queue length.
2. **Deadline/KV-aware placement.**  Put KV slab id, bytes and NUMA node in the
   task record; make `nsched_steal` prefer a victim whose KV node matches the
   thief and whose deadline has slack.  This turns the scheduler into a
   placement policy for F6.
3. **Speculative tool-call admission.**  Reserve a fraction of each budget for
   tool calls and admit speculative branches only when deadline slack is
   positive; on a miss, park the branch and keep the committed trace.  The
   existing budget/deadline flags are the enforcement point.
4. **Live-generation handoff.**  Migrate an agent with its generation epoch,
   KV epoch and trace head; the destination starts on the new weight
   generation while the source drains the old one.  `nsched_migrate` already
   stamps an epoch and requests a destination IPI.

## Suggested next work

- Wire `nsched_*` current/trap-frame switching into F1's AP runtime.
- Add the per-task KV/NUMA fields and a same-node steal preference (F3/F6).
- Widen affinity to the 4096-core bitmap and pull `NC_NODE` hints (F3/F4).
- Add speculative admission and generation handoff (F13/F5).

## F1 AP policy addendum (2026-12-04)

The F1 AP runtime now has a per-CPU NanCore-style record and task-frame
substrate at:

```
0x60000 + cpu*0x100   record: +5 trap-frame base, +14/+15 queue, +27 count,
                              +32 current
0x61000 + (cpu*2+t)*0x100  task frame: state,next,pc,r1,r2,r3,count,magic
```

`nsch_switch(ci,t)` saves the per-core state page (r1/r2/r3) into the current
task frame, sets `current`, loads the next task's frame into the page, runs
its block twice and stores the updated frame.  Two tasks per CPU (PC0 +1 and
PC1 +2) are switched A->B->A on both real APs; the second A run resumes from
the saved r1, proving the trap-frame round-trip.

`qgate64smpnsch` expects:

```
BLOCK NSCH core0 cur=0 a=0x14 b=0x34 ac=2 bc=1 timer=1 ipi=1
BLOCK NSCH core1 cur=0 a=0x24 b=0x44 ac=2 bc=1 timer=1 ipi=1
BLOCK SMP NSCH PASS
```

The substrate keeps policy out of the C runtime: the existing `nsched_*`
NaN layer owns budget/deadline/steal/affinity decisions and can write the same
record fields.  The remaining integration is to execute the NaN `nsched_*`
functions on the APs rather than only the substrate record.


## Real nsched_* on both APs (2026-12-04)

The NanCore table base is now per-context: context word +17 holds `nc_base`
(0 = default 0x400000), set by `nsched_nc_base(ctx,base)` before
`nsched_init`.  This lets each physical AP use a private 64-word record range
without cross-zeroing another CPU's record.

`src/tests/nansched_ap_test.nas` runs the real policy on each AP:

- private context/ops/arena/frames at `0x2000 + cpu*0x2000`;
- private NanCore record at `0xF000 + cpu*0x80`;
- two tasks, 64 pop/tick/preempt rotations, frame counters and last/current;
- results at `0x8000 + cpu*16`.

The S1 C runtime under `-DNSCHED_AP` keeps task B blocked, runs the image as
task A, exposes `P_IPIS` (0x4E0E) for the IPI wait, and prints the exact
two-CPU transcript.  `tools/nansched_ap_gate.sh` passes:

```
NSCHED AP cpu=0 a=32 b=32 sw=64 last=1 q=2 cur=0xFFFF timer=1 ipi=1
NSCHED AP cpu=1 a=32 b=32 sw=64 last=1 q=2 cur=0xFFFF timer=1 ipi=1
NSCHED AP PASS cpus=2
```

`nansched_mp_gate` (2/4 logical CPUs), `nansched_native_gate`, `nansmp_gate`
(2/4 real APs), and the seven block-path gates remain green.

## KV/NUMA-aware steal (2026-12-04)

Task records now use the existing payload words:

```
+13  KV slab id      +14  KV bytes      +15  NUMA node
```

The context carries `+18 node map` (a per-CPU word array, 0 = none) and
`+19` node-aware steal count.  New APIs:

- `nsched_kv(ctx,id,slab,bytes,node)` / `nsched_kv_get(ctx,id,out3)`;
- `nsched_node_map(ctx,base)` (zeroes the per-CPU map, 0 disables);
- `nsched_cpu_node(ctx,cpu,node)`.

`nsched_steal` still requires an empty thief queue.  When a node map exists
it scans victim queues (starting at thief+1) for an affinity-eligible task
whose `KVNODE` equals the thief's node:

1. pass 1 accepts `deadline == 0` (no deadline) or `deadline > tick`;
2. pass 2 accepts any deadline (expired tasks still migrate by node).

A match is removed from the victim queue under its lock, enqueued on the
thief, and counted in `C_KVSTEALS`.  With a node map but no distance matrix,
a miss falls back to the original FIFO head loop.  With a distance matrix the
scan has already covered every reachable node, so a miss returns `NSD_NONE`
instead of blind-FIFO stealing from an excluded node; contexts without a node
map keep the exact legacy FIFO order and counters.

`src/tests/nansched_kv_test.nas` / `tools/nansched_kv_gate.sh` prove six
scenarios: same-node task with slack past an older other-node head; expired
same-node head skipped for a live same-node task; both tasks expired so pass 2
picks the same node; an affinity-ineligible head skipped; no-map FIFO
fallback; and empty victims.  The gate emits exactly `O`, and
`nansched_mp_gate` (2/4 logical CPUs) remains green on the legacy path.

## Distance-ordered steal (2026-12-04)

Context `+20` now holds an optional `N*N` SLIT distance matrix and `+21` the
node count; `+22` counts KV migrations, `+23` is the admission table and
per-CPU stats moved to `+24`.  `nsched_node_dist(ctx,matrix,count)`
installs the matrix (`count == 0` clears it).  The matrix is row-major with
`10..254` reachable and `255` unreachable, matching the nnuma SLIT block, so
the importer can pass the distance area and node count directly.

`nsched_steal` now orders victim nodes as:

1. local node, pass 1 (no deadline or positive slack), then pass 2;
2. every other reachable node by ascending `(distance, node id)` -- a full
   pass 1 over that order (live tasks anywhere beat expired tasks), then a
   full pass 2 over the same order;
3. if every reachable node misses, `NSD_NONE` -- a configured distance matrix
   never falls back to a blind FIFO steal from an excluded node.

A missing node map, or a node map without a distance matrix, keeps the earlier
local + FIFO behavior exactly.

`src/tests/nansched_kv_test.nas` S7-S10 prove the 4-node asymmetric cases:
nearest-over-farther and the lower-id tie-break; continuation to the
next-nearest when the nearest queue has no matching task; a live far task
taken in pass 1 before an expired near task; and pass-2 distance order when
every task is expired.  `nansched_kv_gate` emits exactly `O`.

Frame note: `nsched_steal` keeps its distance state in slots 16..23 only.
Caller slots at or above 24 overlap the callee frame because the caller uses
`NSD_FRAME` (40) while `nsd_steal_node` uses `NSD_SFRAME` (24); future edits
must keep persistent state below slot 24.

## KV migration and epoch fence (2026-12-04)

The task record is now 29 words.  Words `+16..+19` extend the KV payload,
`+20..+23` carry block metadata and `+24..+28` hold affinity/admission/trace
extensions:

```
+16 KV epoch   +17 KV owner CPU   +18 KV fence epoch (0 = committed)   +19 flags
```

`nsched_kv` bumps the epoch, clears the fence and records the owner.
`nsched_kv_read(ctx,id,epoch,out3)` returns `NSD_STALE` (5) unless the epoch is
current and the fence is clear.  `nsched_kv_commit(ctx,id,epoch)` is
idempotent for an already-committed generation.

`nsched_migrate` on a task with non-zero KV bytes:

1. refuses with `NSD_BUSY` if a previous fence is still pending;
2. retargets `KVNODE` to the destination's node-map entry (if configured);
3. bumps the KV epoch, records the destination as owner and sets
   `KVFENCE = KVEPOCH`;
4. drains the source queue (or clears the running current) and parks the task
   in state `NSD_FENCE` instead of enqueueing it on the destination.

`nsched_kv_commit` then takes the destination queue lock, sets the task
READY, enqueues it, clears the fence under the same lock, records `MIG_IN`,
sends the reschedule IPI and fences.  A reader can therefore never observe a
committed new generation before the task is actually queued.  Tasks with
`KVBYTES == 0` keep the original immediate-enqueue migration path.

`nansched_kv_test` S11-S13 prove the drain/fence/commit/start handoff, stale
old-generation reads, stale uncommitted reads, BUSY remigration while fenced,
idempotent commit without a duplicate enqueue, node retargeting, and the
non-KV compatibility path.  The KV gate emits exactly `O`.

## Tier-aware KV placement (2026-12-04)

Task KV flags (`+19`) use bits 0..1 for the placement tier
(`0=HBM`, `1=CXL`, `2=PMEM`, `3=reclaim`); `nsched_kv_tier` updates them
without disturbing the other flag bits.  `src/lib/nansched_kv.nas` binds the
scheduler to real `nheap` contexts:

```
nkv_place(ctx,id,bytes,node,heaps[3]) -> 0/-1
```

`nkv_place` rounds the byte count up to 4 KiB pages, tries the HBM, CXL and
PMEM heaps in order, then records the slab base, bytes, node and tier in the
task.  It returns `-1` when every tier is full.  The heaps are caller-owned,
so the placement budget is the union of the extents added to each tier.

The steal scan now rejects a tier-2 (PMEM) task whose KV node differs from the
thief's node: the cold slab stays on its home node even when the task is
stealable.  A PMEM task whose KV node equals the thief's node is local and can
be stolen normally.

`nansched_kv_test` S14-S17 cover a real one-page-per-tier fallback
(tier 0 -> 1 -> 2 with slab bases 0x100000/0x200000/0x300000 and an all-full
failure), a remote PMEM head skipped for a hotter remote task behind it, a
local PMEM steal, and a remote-only PMEM queue returning `NSD_NONE`.

## Block cache and trap frame (2026-12-04)

Task words `+20..+23` bind the scheduler record to the block runtime:

```
+20 block key   +21 block epoch   +22 trap-frame base
+23 block counters (hits << 16 | misses)
```

`nsched_block(ctx,id,key,epoch)` and `nsched_frame(ctx,id,base)` set the
metadata; `nsched_block_result(ctx,id,hit)` increments the packed counters;
`nsched_block_get(ctx,id,out4)` returns `{key,epoch,frame,counters}`.

`nansched_block_test` models a one-entry per-CPU cache.  Two tasks own
two-stage blocks: stage `pc=0x100` adds 0x10 and moves to `0x104`; stage
`0x104` adds 0x01 and returns to `0x100`.  Every dispatch does a cache lookup,
records hit/miss, then resumes the block from the task's saved frame.  After
preempting a task at `pc=0x104`, the next dispatch continues at `0x104`
instead of restarting, so `r1` grows 0x10 -> 0x20 -> 0x21 -> 0x31 -> 0x32 ->
0x42.  An epoch bump forces a miss.  The counters are exactly `0x20003` (two
hits, three misses) and `0x00000001`.

The native F1 AP runtime now uses the same fields.  Each C task frame
mirrors `+20..+23`; `nsch_switch` compares `(key, epoch)` against the
per-core cache and, on a miss, reloads both stage code pointers from the
shared PC->code table.  The task's saved pc selects stage 0 or 1, so a task
preempted after stage 0 resumes at stage 1 on its next dispatch.  The
per-task 16:16 counters are updated in C.

`nsch_run_cpu` dispatches `A(stage0)`, `A(stage1)`, `B(stage0)`,
`B(stage1)`, bumps A's epoch to 2, then `A(stage0)`.  `qgate64smpnsch`
checks both real APs: `a=0x14/0x24`, `b=0x33/0x43`, `ac=3`, `bc=2`,
A hits/misses `1/2`, B hits/misses `1/1`, saved pc `1`, the guest words at
0x100/0x120/0x200/0x220, `timer=1` and `ipi=1`.  A stage-0 preemption is
followed by a stage-1 resume, and the epoch bump forces the expected miss.

## Steal hysteresis (2026-12-04)

`nsd_steal_node` applies two guards before the deadline-mode check:

- a queued task with a pending KV fence is never stolen (a migrating
  generation must not move again);
- if the victim's running task has consumed fewer than `NSD_HOT_TICKS` (2)
  ticks of its quantum, non-urgent queued tasks are skipped.  A task with no
  deadline, or with `deadline > tick + NSD_URGENT_TICKS` (2), is non-urgent; a
  nearer deadline overrides the hysteresis.

`nansched_kv_test` S18-S20 prove all three states: a hot victim with a
non-urgent task returns `NSD_NONE`; the same hot victim with a near deadline
is stolen; and two ticks consume the hysteresis window so the non-urgent task
becomes stealable.

## 4096-bit affinity (2026-12-04)

Task word `+24` points at an optional 128-word (4096-bit) affinity bitmap; a
zero pointer leaves the classic 32-bit `+3` mask as the fast path.  The
scheduler cap is now `NSD_MAX_CPUS = 4096`.

`nsd_aff_test(mask32,bitmap,cpu)` is the common predicate:
`cpu < 32` uses the single word, otherwise the bitmap word
`bitmap[cpu >> 5]` bit `cpu & 31`.  `nsd_aff_ok(rec,cpu)` loads the record
fields and tail-jumps to it, so push, migrate, migrate_request, the steal
head check and the post-dequeue check all share one implementation.

New APIs:

- `nsched_affinity_wide(ctx,id,mask32,bitmap)` stores both forms (either side
  may be zero as long as one is non-zero);
- `nsched_affinity_nc(ctx,id,node,bitmap)` zeroes the bitmap and builds both
  forms from the NanCore `NC_NODE` field of every CPU;
- `nsched_affinity_get(ctx,id,cpu)` queries any CPU up to 4095.

`nansched_aff_test` builds a 64-CPU context.  It proves node-1 masks from
`NC_NODE`, moves CPU5 from node 0 to node 1 and rebuilds (fast bit 5 plus
bitmap word 1), checks the fast push allow/reject, pushes through the bitmap
on CPU32, queries bit 4095, and proves a CPU40 thief can steal a
CPU0+CPU40-affine task but not a CPU0-only task.

## Speculative admission and deadline parking (2026-12-04)

The context admission pointer (`+23`) names a six-word table:

```
[cap0, cap1, cap2, used0, used1, used2]   class 0=interactive 1=batch 2=spec
```

Task words `+25/+26/+27` hold the admitted class, reserved ticks and state
(`0=none`, `1=admitted`, `2=parked`).

- `nsched_admit(ctx,id,class,ticks)` charges the class reserve and returns
  `NSD_BUSY` when `used[class] + ticks > cap[class]`; the task must be FREE.
  Each class has its own reserve, so a speculative call cannot consume the
  interactive budget.
- `nsched_admit_release` returns the ticks to the class reserve (clamped) and
  clears the state; `nsched_admit_resume` recharges a parked call and sets the
  task FREE for a new push.
- `nsched_admit_get` returns `{class,ticks,state}`.
- On a deadline miss, `nsched_tick` releases the admitted call's ticks, marks
  the admission state PARKED, sets the task state `NSD_PARK`, clears the
  destination current slot and returns preempted.

`nansched_admit_test` uses caps 6/4/2.  It admits interactive 4, rejects
interactive 3, rejects speculative 3, admits speculative 2, proves the
interactive used count is unchanged (4), releases the speculative call,
re-admits 1, fills interactive to 6, misses a deadline (tick 2 > deadline 1)
to park the call, verifies used0 drops 6 -> 4, then resumes (4 -> 6) and
releases (6 -> 4).  Admission state follows 1 -> 2 -> 1 -> 0.

## Live-generation handoff (2026-12-04)

Task word `+28` is the live trace head (a generation marker).  `nsched_trace`
sets it and `nsched_trace_get` reads it; migration leaves it untouched.

A KV task with a trace head uses the existing handoff: `nsched_migrate`
drains the source, bumps the task epoch (`+10`) and KV epoch (`+16`), sets the
destination KV fence, retargets `KVNODE` and parks the task.  `nsched_kv_read`
rejects the old generation until `nsched_kv_commit` publishes the new epoch
and starts the task on the destination.  The trace head remains readable
while parked and after the start, so the new generation resumes with the same
trace identity.

`nansched_kv_test` S21 proves: source/destination queues are empty after the
migration, the 0xABCD trace survives, the task epoch is 1, the old KV epoch
returns `NSD_STALE`, commit starts the task (qlen1=1), the trace is unchanged,
and the new epoch reads node 1.

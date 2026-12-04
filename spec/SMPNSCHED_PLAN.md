# nansched F1 AP substrate plan

Status: implemented and gated.  Master item: "Wire nsched_*
per-CPU current/trap-frame switching into the F1 AP runtime; keep nsch_*
process policy above the substrate queue layer."

## Implemented

Per-CPU record at `0x60000 + cpu*0x100`:

```
+5  trap-frame base
+14 queue head  +15 queue tail  +27 count
+32 current task
```

Two task frames per CPU at `0x61000 + (cpu*2+t)*0x100`:

```
+0 state +1 next +2 pc
+3 r1 +4 r2 +5 r3 +6 count +7 magic
```

`nsch_switch(ci,t)`:

1. save the current state page r1/r2/r3 into the current task frame;
2. set the record current;
3. load the next task's pc/r1/r2/r3 into the state page;
4. dispatch the block twice;
5. store the updated r1/r2/r3 and increment the task run count.

The BSP and AP each run `A -> B -> A`; the second A run resumes from the
saved r1, so the trap-frame round-trip is observable.

## Gate

`tools/qgate64smpnsch.sh` compiles with
`-DBLOCK_SMP -DBLOCK_SMP_CACHE -DBLOCK_SMP_TIMER -DBLOCK_SMP_NSCHED` and
expects:

```
BLOCK NSCH core0 cur=0 a=0x14 b=0x34 ac=2 bc=1 timer=1 ipi=1
BLOCK NSCH core1 cur=0 a=0x24 b=0x44 ac=2 bc=1 timer=1 ipi=1
BLOCK SMP NSCH PASS
```

It also checks the guest words at 0x100/0x200/0x120/0x220 (+cpu) and both
CPUs' timer/IPI counters.  The other six native gates remain green.

## Real nsched_* policy on APs

`nansched_mp` now takes a per-context NanCore base at context +17
(`nsched_nc_base(ctx,base)`; 0 keeps 0x400000).  `nansched_ap_test.nas` runs
on each real AP with a private context/arena/frames at `0x2000+cpu*0x2000` and
a private record at `0xF000+cpu*0x80`, rotates two tasks 64 times, waits for
the BSP IPI via `P_IPIS`, and writes results at `0x8000+cpu*16`.  The
`NSCHED_AP` C path runs the image as task A (task B blocked) and prints:

```
NSCHED AP cpu=0 a=32 b=32 sw=64 last=1 q=2 cur=0xFFFF timer=1 ipi=1
NSCHED AP cpu=1 a=32 b=32 sw=64 last=1 q=2 cur=0xFFFF timer=1 ipi=1
NSCHED AP PASS cpus=2
```

All scheduler gates pass: `nansched_mp_gate` (2/4 logical), 
`nansched_native_gate`, `nansched_ap_gate`, `nansmp_gate` (2/4 APs), plus the
block-path C substrate gate and the seven block gates.

## KV/NUMA-aware steal (2026-12-04)

Task payload words +13/+14/+15 now hold KV slab id, byte count and NUMA node;
context +18 holds an optional per-CPU node map and +19 counts node-aware
steals.  `nsched_kv`, `nsched_kv_get`, `nsched_node_map` and
`nsched_cpu_node` manage the fields.

`nsched_steal` first scans victim queues for an affinity-eligible same-node
task with positive deadline slack, then same-node without slack (expired),
then falls back to the legacy FIFO head.  A context without a node map takes
the legacy path unchanged.

`tools/nansched_kv_gate.sh` (`src/tests/nansched_kv_test.nas`) proves the six
policy cases and exact counters; `nansched_mp_gate` (2/4 CPUs),
`nansched_ap_gate`, `nansched_native_gate` and `nansmp_gate` stay green.

## Distance-ordered victim nodes (2026-12-04)

Context +20 carries an optional N*N SLIT matrix and +21 the node count;
`nsched_node_dist` installs or clears it.  After the local two passes,
`nsched_steal` walks other reachable nodes in ascending `(distance, node id)`
order, doing a complete positive-slack pass before the expired pass, then
falls back to FIFO.

`nansched_kv_gate` S7-S10 prove nearest/tie-break, next-nearest continuation,
slack-over-distance, and pass-2 ordering on a 4-node asymmetric matrix.

## KV migration and epoch fence (2026-12-04)

The task record grows to 20 words with KV epoch/owner/fence/flags at
+16..+19; context +22 counts KV migrations (stats move to +23).

`nsched_migrate` retargets a KV task to the destination node, bumps the KV
epoch, drains the source and parks the task in `NSD_FENCE`.  `nsched_kv_read`
rejects stale generations and pending fences.  `nsched_kv_commit` starts the
parked task on its owner CPU, enqueues it under the destination lock and
publishes the new epoch; committing twice is harmless.  Non-KV tasks keep the
immediate enqueue path.

`nansched_kv_gate` S11-S13 prove the drain/fence/commit/start handoff, BUSY
remigration, idempotent commit, node retargeting and non-KV compatibility.

## Tier-aware KV placement (2026-12-04)

KV flags bits 0..1 carry the tier (`nsched_kv_tier`).  `nansched_kv.nas`
provides `nkv_place`, which rounds bytes to 4 KiB pages and tries real nheap
HBM -> CXL -> PMEM contexts, recording slab/bytes/node/tier and failing when
all tiers are full.

The steal scan skips a PMEM task whose KV node is remote; with a distance
matrix it scans every reachable node and returns `NSD_NONE` rather than
blind-FIFO stealing from an excluded node.  `nansched_kv_gate` S14-S17 prove
the tier fallback, remote skip, local PMEM steal and remote-only case.

## Block-cache key and trap frame (2026-12-04)

Task words +20/+21 carry a block key/epoch, +22 the trap-frame base and +23
packed 16:16 hit/miss counters; `nsched_block`, `nsched_frame`,
`nsched_block_result` and `nsched_block_get` manage them.

`nansched_block_gate` models a one-entry cache and a two-stage block:
miss/hit on the same key/epoch, epoch-bump miss, mid-block preemption
resuming from frame pc 0x104, exact counters (0x20003 and 1) and bad-id
validation.  The native F1 AP C runtime now mirrors the same `+20..+23`
fields: `nsch_switch` keys its per-core cache by `(key,epoch)`, caches both
stage code pointers and resumes a preempted task at its saved stage pc.
`qgate64smpnsch` proves `A(stage0) -> A(stage1) -> B(stage0) -> B(stage1) ->
A(epoch2)` on two real APs with a=0x14/0x24, b=0x33/0x43, ac=3/bc=2,
A 1/2 hits/misses, B 1/1 and pc=1.

## Steal hysteresis (2026-12-04)

The steal scan rejects pending KV fences and, while the victim's current task
is within its first `NSD_HOT_TICKS` (2) ticks, skips non-urgent tasks.
Deadlines within `NSD_URGENT_TICKS` (2) override the skip.  `nansched_kv_gate`
S18-S20 prove the hot/non-urgent skip, the urgent override and the post-window
steal.

## 4096-bit affinity (2026-12-04)

Task +24 points at an optional 128-word bitmap; zero keeps the 32-bit fast
path.  `nsd_aff_test`/`nsd_aff_ok` are used by push, migrate,
migrate_request and both steal checks.  `nsched_affinity_wide`,
`nsched_affinity_nc` (NC_NODE-derived) and `nsched_affinity_get` manage the
wide form; `nansched_aff_gate` proves mask construction, fast/bitmap pushes,
bit 4095 and CPU40 steal allow/deny.

## Speculative admission (2026-12-04)

Context +23 points at `[cap0,cap1,cap2,used0,used1,used2]` (interactive,
batch, speculative); task +25/+26/+27 hold class, reserved ticks and state.
`nsched_admit`/`release`/`resume`/`get` enforce per-class reserves, and
`nsched_tick` parks an admitted call on a deadline miss, releasing its ticks.
`nansched_admit_gate` proves admitted/rejected speculative calls, untouched
interactive budget, and the 1->2->1->0 parking/resume cycle.

## Live-generation handoff (2026-12-04)

Task +28 carries the trace head.  KV migration preserves it through the
drain/park/commit path: task epoch and KV epoch advance, the source drains,
the destination fence gates the start, and the old KV generation is rejected
until commit.  `nansched_kv_gate` S21 proves the 0xABCD trace survives, the
queues are empty mid-handoff, and the new generation starts on node 1.

# smpblock — F1 real-AP immutable block runtime

Status: implemented and gated (2026-11-26).  Agent slot B2.

## Scope

F1: two real CPUs execute one immutable NaN-emitted block with per-core CR3
roots and genuinely shared guest word memory.  The block is straight-line:

```
ADDI r1,r1,1
ST   r1,r2,0
ST   r1,r3,0
HALT
```

The per-core state window `0x50000..0x50FFF` contains `r1/r2/r3`, FLAGM and
the guest mask.  The block bytes live once at `0x51000`; guest words live at
`0x200000`.  Both are identity mapped under both roots.  Only the state
window differs.

## Files

- `src/tests/xlate64_smpblock.nas` — translator driver for the four-word
  block, output byte base `0x20000`.
- `src/tests/native64/s1_smp.c` — `#ifdef BLOCK_SMP` real-AP path; the
  existing `nansmp` path is unchanged when the define is absent.
- `tools/qgate64smpblock.sh` — translate, extract, embed, boot `-smp 2`,
  exact COM1 diff.
- `spec/agents/smpblock.md` — this note.

No C was added outside `src/tests`, and no product source was touched.

## Translation and extraction

The gate runs the NaN translator driver with `nmk.awk` and `nan_cli`, dumps
4096 bytes at `0x20000`, finds the final `C3` (the block's `RET`), and checks
the emitted byte prefixes before embedding it.  This run produced a
**159-byte** block with exactly one `C3`.  The first bytes are:

```
8b 04 25 04 00 05 00   mov eax,[0x50004]      ; r1
05 01 00 00 00         add eax,1
89 04 25 04 00 05 00   mov [0x50004],eax
...
c7 04 25 00 0c 05 00   mov dword [0x50C00],1  ; HALT
01 00 00 00
c3                     ret
```

The gate asserts the ADDI prefix, the `r2`/`r3` base loads, the `r1` store
value load, the HALT tail, one `C3`, and a size of at most 4 KiB.

## Page tables and state

Each CPU gets a 16 KiB 4-level root:

| CPU | CR3 root | private 0x50000 page |
|---|---|---|
| 0 | `0x38000` | `0x70000` |
| 1 | `0x3C000` | `0x71000` |

Root layout: PML4 -> PDPT -> PD.  PD[0] points at a PT that maps the first
2 MiB with 4 KiB pages and overrides PT[0x50] to the core's state page.
PD[1..511] are 2 MiB identity pages, so `0x51000` (block), `0x200000`
(guest words), AP stacks at `0x300000+`, and the kernel remain shared
identity mappings.  PD[1] covers guest memory and AP stacks; the block page
is inside the PT-covered first 2 MiB and its PT entry is identity.

State initialization:

```
+0x004 r1 = 0x10 | (cpu << 4)   -> 0x10 / 0x20
+0x008 r2 = 0x100 + cpu         -> 0x100 / 0x101
+0x00C r3 = 0x200 + cpu         -> 0x200 / 0x201
+0x400 FLAGM = 0
+0x404 guest-word mask = 0x1FFFFF
```

The assignment prose said `r1=0x10+cpu`; that would produce `0x11` and
`0x12`, contradicting the required transcript.  The state therefore uses a
nibble per core (`0x10 + (cpu << 4)`) so the single `ADDI` produces the
required `0x11` / `0x21`.  This matches the earlier `qgate64core2` proof,
which used `0x10` / `0x20`.

## Execution path

1. BSP initializes the console, LAPIC, IDT, MADT discovery; prints
   `BLOCK SMP cpus=2`; requires exactly two CPUs.
2. `init_guest` copies the 159-byte block to `0x51000`, the AP trampoline to
   `0x8000`, and clears guest word memory.
3. The BSP builds both roots and initializes both private state pages.
4. `start_ap(1)` uses the existing INIT-SIPI-SIPI path, but under
   `BLOCK_SMP` writes root `0x3C000` into the trampoline boot block instead
   of the BSP CR3.  The AP therefore enters long mode directly on its own
   root.
5. AP entry (IF=0): loads the shared IDT, publishes `online=1`, calls
   `0x51000`, publishes `finished=1`, halts.
6. BSP switches CR3 to `0x38000`, calls the same `0x51000`, and waits for
   the AP's `finished` flag.
7. For each CPU the BSP switches to that CPU's root, reads `r1` at
   `0x50004`, then reads `slot` and `done` from the shared guest words at
   `0x100+cpu` and `0x200+cpu`.

A boot-CR3 AP would leave its private state page at its initialized value
and write `slot=1`; the observed `r1=0x21 slot=0x21 done=0x21` on CPU1 can
only come from the AP executing the shared block under root `0x3C000`.

## Gate transcript

```
$ sh tools/qgate64smpblock.sh
block 159 bytes
NAN0S BLOCK SMP x86_64
BLOCK SMP cpus=2
BLOCK SMP core0 r1=0x11 slot=0x11 done=0x11
BLOCK SMP core1 r1=0x21 slot=0x21 done=0x21
BLOCK SMP PASS
qgate64smpblock: PASS (2 real CPUs, one immutable 159-byte NaN-emitted block, per-core CR3 state, shared guest memory)
```

The COM1 file is compared byte-for-byte with the five required lines; the
gate also checks `nmk CMD=check` (0 mismatches), the 64 KiB image limit,
`__bss_end <= 0x30000`, the 512-byte boot fixture, and the 4 KiB trampoline
limit.  `BLOCK_SMP` compiles warning-free with `-Wall -Wextra`.

## Regression

```
$ sh tools/nansmp_gate.sh
nansmp: PASS (-smp 2: 2 CPUs, NaN A/B, IPI reschedule, LAPIC timer, atoms, 189-word image)
nansmp: PASS (-smp 4: 4 CPUs, NaN A/B, IPI reschedule, LAPIC timer, atoms, 189-word image)
nansmp: RESULT PASS (x86_64 S1 2-CPU and 4-CPU prototype, exact transcripts)
$ sh tools/qgate64core2.sh
CORE2 PASS
qgate64core2: PASS (one immutable block, two CR3 roots, per-core r1/slot, shared code/guest memory)
$ sh tools/no_c_outside_tests.sh
no_c_outside_tests: PASS (src outside src/tests is C-free)
```

`git status` also shows the other agent's `src/lib/nansched_*` and
`nansched_mp_test.nas` work; those files were not read or modified here.

## Frontier ideas

1. **Per-core block cache.**  Replace the fixed 159-byte page with a per-core
   `(guest pc -> code)` table whose entries point at shared immutable block
   pages.  The state window and CR3 machinery stay the same; only the lookup
   and cache generation become local.  A multi-block program then proves
   dispatch on APs without copying code.
2. **AP-local interrupts.**  Enable the AP LAPIC timer and reschedule IPI
   after `finished`, so each CPU can take a timer/IPI while executing shared
   blocks.  The next gate can require `timer=1 ipi=1` on both CPUs and a
   preemption point between blocks, folding the F1 runtime into `nansmp`.
3. **Scheduler handoff.**  Put a small `(pc, state page, guest base)` work
   item in shared memory and have CPU0 hand a second block to CPU1 with
   `nsp_ipi`; CPU1 executes it under its existing root.  This proves block
   dispatch, not just one fixed entry, and gives F2 its real cross-core
   wakeup.
4. **Per-core trap/SVC and CR3 generations.**  Add a TSS/IST per AP and a
   trap vector that saves the per-core state page, plus a CR3 generation
   word for block reload/TLB shootdown.  A migration gate can then move a
   guest context between the two roots and require the same result.

## Per-core block cache addendum (2026-12-03)

The next smpblock slice adds a shared `guest PC -> code` table and a per-core
one-entry immutable-block cache.

Layout:

```
0x51000  block 0 (PC 0, ADDI r1,r1,1)         159 bytes
0x51100  block 1 (PC 1, ADDI r1,r1,2)         159 bytes
0x52000  shared table: entry[pc] = {code,size}
0x50000  per-core private state page:
  +0x004 r1  +0x008 r2  +0x00C r3
  +0x400 FLAGM  +0x404 guest mask
  +0x408 shared table pointer
  +0x40C cached PC  +0x410 cached code
  +0x414 hits       +0x418 misses
```

`block_dispatch(pc)` compares `pc` with the private cached PC.  A hit
increments the private hit counter and calls the cached code address.  A miss
reads the shared table, fills the private cached PC/code, increments the
miss counter, and calls the shared code address.  The code bytes never enter
the private page.

`qgate64smpcache` translates two four-word blocks with the same `x64_block`
backend, embeds them once, and boots QEMU with two CPUs.  CPU0 runs
`block_dispatch(0)` twice; CPU1 runs `block_dispatch(1)` twice.  The BSP then
switches to each root and reads the private r1/cache counters plus the shared
guest words.  The AP's private page at 0x50800 is checked to be zero.

Transcript:

```
NAN0S BLOCK SMP CACHE x86_64
BLOCK SMP CACHE cpus=2
BLOCK CACHE core0 pc=0 r1=0x12 slot=0x12 done=0x12 hit=1 miss=1 priv=0
BLOCK CACHE core1 pc=1 r1=0x24 slot=0x24 done=0x24 hit=1 miss=1 priv=0
BLOCK SMP CACHE PASS
```

The second dispatch on each CPU is a cache hit, and CPU1 executes block 1
from the shared address 0x51100 while CPU0 executes block 0 at 0x51000.
`qgate64smpblock` remains green for the single-block path.

## Timer/IPI + scheduler task addendum (2026-12-04)

The block path now runs under the per-CPU scheduler task state and enables
local timers/IPIs after the block:

- `block_run_task(ci,pc)` marks task 0 running (`task[0].state=2`,
  `cur=0`), dispatches the PC twice through the per-core cache, then marks the
  task done (`state=3`, `cur=0xFFFFFFFF`);
- each block root is 0x5000 bytes and adds a 4th-1 GiB PD mapping the
  0xFEE00000 LAPIC page, so the AP can call `lapic_init` and receive timer/IPI
  interrupts;
- the AP sets `online=2` after `lapic_init`, enables interrupts, arms its
  one-shot LAPIC timer, and waits for a reschedule IPI;
- the BSP waits for each AP's `online=2`, sends the AP IPI, arms its own
  timer, sends itself an IPI, and waits for both counters;
- the transcript checks `timer=1 ipi=1 sched=1` on both CPUs in addition to
  the cache/table/block results.

```
NAN0S BLOCK SMP CACHE x86_64
BLOCK SMP CACHE cpus=2
BLOCK SCHED core0 pc=0 r1=0x12 slot=0x12 done=0x12 hit=1 miss=1 priv=0 timer=1 ipi=1 sched=1
BLOCK SCHED core1 pc=1 r1=0x24 slot=0x24 done=0x24 hit=1 miss=1 priv=0 timer=1 ipi=1 sched=1
BLOCK SMP SCHED PASS
```

`qgate64smpcache` (cache only) and `qgate64smpblock` (single block) remain
green; the new gate is `tools/qgate64smpsched.sh`.

## Cross-core handoff addendum (2026-12-04)

CPU0 now publishes a block work item and wakes CPU1 by IPI; CPU1 runs the
handed block under its own root.

Shared descriptor at 0x53000:

```
+0 seq   published sequence (0 = empty)
+4 pc    guest PC to dispatch
+8 done  sequence acknowledged by the AP
```

Flow:

1. CPU1 sets `online=2` after its LAPIC is ready, enables interrupts and waits
   for the wake IPI.
2. CPU0 runs its own task 0/PC0, then publishes `{seq=1,pc=1,done=0}`,
   `mfence`, and sends the wake IPI.
3. CPU1 reads `pc`, dispatches it twice through its per-core cache and root,
   and stores `done=seq`.
4. CPU0 waits for `done`, sends the reschedule IPI, arms its timer and
   self-IPIs.  CPU1 arms its timer and waits for `ipis>=2`.

The transcript checks the handoff and the separate wake/reschedule IPIs:

```
BLOCK HANDOFF core0 pc=0 r1=0x12 slot=0x12 done=0x12 hit=1 miss=1 priv=0 timer=1 ipi=1 sched=1 handoff=0
BLOCK HANDOFF core1 pc=1 r1=0x24 slot=0x24 done=0x24 hit=1 miss=1 priv=0 timer=1 ipi=2 sched=1 handoff=1
BLOCK SMP HANDOFF PASS
```

The AP's r1=0x24 (not 0x12) and its private hit/miss counters prove it ran the
handed block under its own CR3 root.  `qgate64smpblock`, `qgate64smpcache` and
`qgate64smpsched` remain green; the new gate is
`tools/qgate64smphandoff.sh`.

## TSS/IST + saved-state frame addendum (2026-12-04)

The per-AP trap entry and per-core frame are implemented:

- each CPU builds its own 5-entry GDT (null/code/data/TSS), loads it with
  `lgdt`, and `ltr`s selector 0x18;
- each 64-bit TSS has `ist1` pointing at a private 16 KiB stack
  (`0x58000 + cpu*0x4000`); all IDT entries use IST=1 under
  `BLOCK_SMP_FRAME`;
- `int3` is routed to `isr_test`; the handler records the saved stack pointer
  and hit count in the per-core frame at `0x57000 + cpu*0x100`;
- the frame also stores magic, cpu, pc, r1 and generation.

`qgate64smpframe` checks both frames: magic/cpu match, one hit, and the saved
`rsp` lies inside that CPU's private IST stack.  Both CPUs also keep the
handoff/timer/IPI/cache results exact.

```
BLOCK HANDOFF core0 pc=0 r1=0x12 slot=0x12 done=0x12 hit=1 miss=1 priv=0 timer=1 ipi=1 sched=1 handoff=0 ist=1
BLOCK HANDOFF core1 pc=1 r1=0x24 slot=0x24 done=0x24 hit=1 miss=1 priv=0 timer=1 ipi=2 sched=1 handoff=1 ist=1
BLOCK SMP HANDOFF PASS
```

Remaining for the master item: a CR3/TLB generation counter, a shootdown IPI
handler that reloads CR3 and acknowledges, and a reloaded block (PC1 with a
different addend) executed after the shootdown.

## CR3/TLB shootdown + reload addendum (2026-12-04)

The final slice of the frame item adds a generation/shootdown protocol and a
reloaded block:

- shared `g_block_gen` and `g_block_ack[2]`;
- `VEC_SHOOT` (0x42) reloads CR3, stores the generation in the per-core frame,
  acknowledges, and counts as an IPI;
- CPU0 waits for the AP LAPIC, copies the third translated block (PC1 +3)
  over the shared 0x51100 slot, updates the table entry, sets generation 2,
  reloads its own CR3, sends the shootdown and waits for the AP ack;
- CPU1 waits for the shootdown IPI, then the handoff wake, runs the reloaded
  block under its own root (+3 twice, r1=0x26), and waits for the reschedule
  IPI (ipis=3).

Transcript:

```
BLOCK RELOAD core0 pc=0 r1=0x12 slot=0x12 done=0x12 hit=1 miss=1 priv=0 timer=1 ipi=1 sched=1 handoff=0 ist=1 gen=2 ack=2 reload=0
BLOCK RELOAD core1 pc=1 r1=0x26 slot=0x26 done=0x26 hit=1 miss=1 priv=0 timer=1 ipi=3 sched=1 handoff=1 ist=1 gen=2 ack=2 reload=1
BLOCK SMP RELOAD PASS
```

All six native gates pass: `qgate64smpblock`, `qgate64smpcache`,
`qgate64smpsched`, `qgate64smphandoff`, `qgate64smpframe`,
`qgate64smpreload`.

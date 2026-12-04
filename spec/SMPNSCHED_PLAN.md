# nansched F1 AP substrate plan

Status: `[~]` substrate implemented and gated.  Master item: "Wire nsched_*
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

## Remaining

Execute the NaN `nsched_*` policy functions on the APs (the current C layer
only provides the record/current/trap-frame substrate); the existing
`nansched_mp_gate` proves the policy on a deterministic single-thread image.

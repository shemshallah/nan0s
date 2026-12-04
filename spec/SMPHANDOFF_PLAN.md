# smpblock cross-core handoff plan

Status: implemented and gated.  Master item: "Add a cross-core block handoff:
CPU0 publishes a work item and wakes CPU1 with nsp_ipi; CPU1 runs the handed
block under its own CR3 root."

## Work item

Shared identity-mapped descriptor at 0x53000:

```
+0 seq   1 when a work item is published
+4 pc    guest PC for block_dispatch
+8 done  seq acknowledged by the AP
```

## Protocol

- CPU0: run task 0/PC0; wait for the AP `online=2` (LAPIC ready); publish
  `{seq=1,pc=1,done=0}`; `mfence`; send the wake IPI.
- CPU1: wait for the wake IPI, read `pc`, run `block_run_task(1,pc)`, store
  `done=seq`, arm its one-shot local timer, wait for `ipis>=2`.
- CPU0: wait for `done`; send the reschedule IPI; enable interrupts, arm its
  timer, self-IPI, wait for `ipis>=1`.
- Both CPUs mark task 0 done (`sched=1`).

The wake IPI also proves the `nsp_ipi` seam: the native block runtime uses the
same LAPIC IPI vector/ISR as the nansmp path.  The reschedule IPI is a second
send, so CPU1 reports `ipi=2` while CPU0 reports `ipi=1`.

## Gate

`tools/qgate64smphandoff.sh` compiles `s1_smp.c` with
`-DBLOCK_SMP -DBLOCK_SMP_CACHE -DBLOCK_SMP_TIMER -DBLOCK_SMP_HANDOFF` and
reuses the two-block translator/blob from the cache gate.  Expected COM1:

```
NAN0S BLOCK SMP CACHE x86_64
BLOCK SMP CACHE cpus=2
BLOCK HANDOFF core0 pc=0 r1=0x12 slot=0x12 done=0x12 hit=1 miss=1 priv=0 timer=1 ipi=1 sched=1 handoff=0
BLOCK HANDOFF core1 pc=1 r1=0x24 slot=0x24 done=0x24 hit=1 miss=1 priv=0 timer=1 ipi=2 sched=1 handoff=1
BLOCK SMP HANDOFF PASS
```

CPU1's r1=0x24 (initial 0x20 + two increments of 2) and its private cache
counters prove it dispatched the handed PC under its own root.  CPU0's
`handoff=0/ipi=1` and CPU1's `handoff=1/ipi=2` distinguish the publisher from
the consumer.  The earlier single-block/cache/timer gates remain green.

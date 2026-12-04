# smpblock timer/IPI + scheduler block task plan

Status: implemented and gated.  Master item: "Enable AP-local LAPIC timer and
reschedule IPI after the F1 block, require timer/IPI counters on both CPUs,
and fold the block path into the nansmp scheduler."

## Scheduler fold

`block_run_task(ci,pc)` runs the immutable block as task 0 in the per-CPU
scheduler state:

```
cur = 0; task[0].state = 2;   /* running */
dispatch(pc); dispatch(pc);   /* per-core one-entry cache */
task[0].state = 3; cur = 0xFFFFFFFF;
```

Both CPUs use the same wrapper, so the block path now enters the scheduler's
task state instead of being called directly from the AP/BSP entry.

## AP-local timer/IPI

Each 0x5000-byte root adds a 4th-1 GiB PD entry for the 2 MiB LAPIC page at
0xFEE00000.  The AP calls `lapic_init`, publishes `online=2`, enables
interrupts, arms a one-shot LAPIC timer (divide 16, 1,000,000 ticks) and waits
for a reschedule IPI.  The BSP waits for `online=2`, sends the AP IPI, arms
its own timer, sends itself an IPI, and waits for both counters.

The existing `smp_timer_isr`/`smp_ipi_isr` update per-CPU `timer_ticks`/`ipis`.
The gate requires `timer_ok=1` and `ipis=1` on both CPUs, plus the block task
state done (`sched=1`).

## Gate

`tools/qgate64smpsched.sh` reuses the two-block translator/blob from the cache
gate and compiles with `-DBLOCK_SMP -DBLOCK_SMP_CACHE -DBLOCK_SMP_TIMER`.
Expected COM1:

```
NAN0S BLOCK SMP CACHE x86_64
BLOCK SMP CACHE cpus=2
BLOCK SCHED core0 pc=0 r1=0x12 slot=0x12 done=0x12 hit=1 miss=1 priv=0 timer=1 ipi=1 sched=1
BLOCK SCHED core1 pc=1 r1=0x24 slot=0x24 done=0x24 hit=1 miss=1 priv=0 timer=1 ipi=1 sched=1
BLOCK SMP SCHED PASS
```

`qgate64smpcache` and `qgate64smpblock` remain green.

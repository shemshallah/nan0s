# smpblock per-AP TSS/IST + saved-state frame plan

Status: implemented and gated.  Master item: "Add per-AP
TSS/IST trap entry, a per-core SVC state frame, and CR3/TLB generation +
shootdown for block reload and migration gates."

## Implemented

- Per-CPU GDT at `0x54000 + cpu*0x100`: null, 64-bit code, 64-bit data, TSS.
- Per-CPU 64-bit TSS at `0x55000 + cpu*0x100` with `ist1` pointing at
  `0x58000 + cpu*0x4000 + 0x3FF0`.
- Per-CPU saved-state frame at `0x57000 + cpu*0x100`:
  `{magic,cpu,pc,r1,gen,ist_sp,ist_hits,reserved}`.
- `block_cpu_init(ci)` builds the GDT/TSS, `lgdt`/`ltr`s it, and zeroes the
  frame.
- Under `BLOCK_SMP_FRAME`, the IDT uses IST=1 for all entries; `int3` is wired
  to `isr_test`, which calls `smp_test_isr(rsp)` and records the per-core
  `ist_sp`/`ist_hits`.
- The BSP and AP each execute `int3`; the gate checks the saved `rsp` is in
  that CPU's private IST stack.

## Gate

`tools/qgate64smpframe.sh` reuses the handoff block pair and transcript, and
adds `ist=1` on both CPUs.  It requires:

- frame magic/cpu/cpu index,
- exactly one IST hit per CPU,
- `ist_sp` within `[0x58000 + cpu*0x4000, +0x4000)`,
- the existing `r1/slot/done/hit/miss/timer/ipi/sched/handoff` values.

## CR3/TLB generation and reload

- Shared `g_block_gen`/`g_block_ack[2]` words.
- `VEC_SHOOT` (0x42) handler reloads CR3, records the generation in the
  per-core frame, acknowledges, and counts the IPI.
- CPU0 waits for the AP LAPIC, copies the third translated block (PC1 +3)
  over 0x51100, updates the table, sets generation 2, reloads its own CR3,
  sends the shootdown, and waits for the AP ack.
- CPU1 waits for the shootdown IPI, then the handoff wake, executes the
  reloaded PC1 block under its own root (+3 twice -> r1=0x26), and waits for
  the reschedule IPI (ipis=3).

`tools/qgate64smpreload.sh` proves generation 2 and ack 2 on both CPUs, CPU0
`r1=0x12/reload=0`, CPU1 `r1=0x26/reload=1`, with IST/timer/handoff results
intact.  The master item is complete.

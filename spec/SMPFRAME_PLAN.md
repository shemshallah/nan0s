# smpblock per-AP TSS/IST + saved-state frame plan

Status: `[~]` first slice implemented and gated.  Master item: "Add per-AP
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

## Remaining

- A shared CR3/TLB generation counter and shootdown vector; the handler
  reloads CR3, stores the generation in the per-core frame and acknowledges.
- A second translated PC1 block with a different addend, copied over the
  shared code slot after the generation bump; the AP must execute the new
  bytes after the shootdown.
- The master item stays `[~]` until that reload gate passes.

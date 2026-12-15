# mem64_high — physical access above 1 GiB

Status: implemented and gated (2026-12-04).

Files:

- `src/tests/native64/mem64.c` — optional `MEM64_HIGH_PA` block maps a 2 MiB
  page at physical 1 GiB through a non-identity virtual address, writes it and
  reads it back.
- `tools/mem64_high_gate.sh` — builds with `-DMEM64_HIGH_PA=0x40000000ULL` and
  boots a 1536 MiB QEMU guest.

## Proof

```
NAN0S MEM64 x86_64
MEM64 LEVELS=5 PHYS=52 VIRT=57
MEM64 HIGH OK PA=0x0000000040000000
MEM64 TABLES=8216 MAP=0x0010010000401000 1G=4195328 2M=2 4K=1
MEM64 PASS
```

The standard `mem64_gate` remains green on 128 MiB.

## Scope

This proves native page tables plus a real load/store at physical 1 GiB, not
just a table walk.  It does **not** prove:

- >4 GiB physical RAM on real hardware,
- 1-4 TB appliance memory,
- ECC/RAS, hotplug, poison pages or MCE recovery.

Those remain marked **HOST** in `spec/READINESS_GAPS.md`.

## Frontier ideas

1. Raise the guest to 5-8 GiB on a real host and map/access 4 GiB and 8 GiB.
2. Add a 1 GiB leaf at high physical memory and a cross-boundary read.
3. Add a page-fault/poison test for an unmapped high physical range.

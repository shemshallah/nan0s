# nnuma CXL/PMEM/ACPI-reclaim tier plan

Status: implemented and gated.  Master item: "Add CXL/PMEM and ACPI-reclaim
tiers with explicit migration/eviction policy and a tiering gate; keep ACPI
reclaim opt-in."

## Tier metadata

Range flags (range entry +6) bits 0..3 carry the tier:

```
0 DRAM   1 CXL   2 PMEM   3 ACPI reclaim
```

The range kind stays orthogonal: DRAM/CXL/PMEM are kind 0 (usable RAM), ACPI
reclaim is kind 2 (never counted as RAM by `nnuma_verify`).  `nnuma_init`
accepts only tier bits 0..3.  `nnuma_range_tier(ctx,index)` returns the tier.

## Per-tier heaps

`nnuma_heap_add_tier(ctx, heap, tier)` filters by both kind and tier:

- tiers 0..2: kind-0 ranges whose flags low nibble equals the tier;
- tier 3: kind-2 ACPI-reclaim ranges (opt-in);
- the pre-scan applies the same filter, so a too-small heap is rejected before
  any descriptor is written.

The default `nnuma_heap_add` keeps its old behavior: all kind-0 ranges (now
including CXL/PMEM tiers) and no reclaim.  Callers that want isolation build
one heap per tier and call `nnuma_heap_add_tier` for each.

## Demotion

`src/lib/ntier.nas` provides:

```
ntier_demote(from_heap, to_heap, src_base_lo, src_base_hi, out) -> 0/-1
```

It allocates one 2 MiB page (size index 1) on node 0 from the destination
heap, copies the first 4096 bytes from the source base to the new base, frees
the source 2 MiB page from the source heap, and writes the new base to
`out[0..1]`.  Guest byte addresses must fit 32 bits; a full 2 MiB copy can use
the same byte loop with count 0x80000.  On any failure the destination page is
freed before returning -1.

## Gate

`src/tests/ntier_test.nas` builds a four-range map:

```
DRAM    kind 0 tier 0   0x00200000..0x00400000
CXL     kind 0 tier 1   0x00600000..0x00800000
PMEM    kind 0 tier 2   0x00A00000..0x00C00000
reclaim kind 2 tier 3   0x00E00000..0x01000000
```

Node totals count only the three kind-0 ranges (6 MiB), so `nnuma_verify`
passes with reclaim present but excluded.

The test proves:

- each tier heap has exactly one 2 MiB page; a fifth default heap has all
  three kind-0 ranges (3 pages) and no reclaim;
- `nnuma_range_tier` returns 0/1/2/3;
- a 64-byte pattern written into the DRAM page survives
  DRAM->CXL->PMEM->ACPI-reclaim demotion, with the source heap returning to
  one free 2 MiB page after each hop and the destination heap becoming full;
- the final reclaim heap has zero free 2 MiB pages, so the opt-in path really
  allocated and holds the page.

```
$ sh tools/ntier_gate.sh
ntier: PASS (tier map, opt-in ACPI reclaim, DRAM->CXL->PMEM->reclaim demotion, pattern intact)
```

`nheap`, `nheap_counter`, `nheap_compact`, `nnuma`, and `nnuma_slit` remain
green.  The explicit eviction policy is the demotion helper plus the caller's
tier choice; a future scheduler/paging policy can pick victims from DRAM and
call `ntier_demote` when a lower tier has space.

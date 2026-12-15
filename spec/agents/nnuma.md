# nnuma — F3 E820/SRAT/NUMA topology + nheap integration

Status: implemented and gated (2026-11-26).  Agent slot B.

## Scope

F3: parse a synthetic E820/ACPI-SRAT-style guest-word table, classify
RAM/reserved/ACPI/MMIO/hole ranges, map physical addresses and APIC ids to
sparse NUMA node ids, expose node counts/ranges/totals, and feed only usable
RAM into `nheap` per-node 4K/2M/1G classes.

## Files

- `src/lib/nnuma.nas` — new pure-NaN topology library.  It includes
  `nheap.nas` (which includes `n64.nas`), so one include provides topology +
  allocator.
- `src/tests/nnuma_test.nas` — synthetic-map proof.
- `tools/nnuma_gate.sh` — gate: `tools/nmk.awk` emit + `aarch64/android/nan_cli`.
- `src/lib/nheap.nas` — two related fixes:
  - scratch moved from `0x3B0` to `0x7800`; larger linked images were about to
    overlap allocator bookkeeping with code (this test's code is ~1.1K words);
  - the fit test now compares `n64_cmp` against `-1` explicitly.  The previous
    `CMP r1,r0; JMP[LT]` treated `-1` (0xFFFFFFFF) as unsigned-greater, so an
    allocation larger than the extent could underflow the extent count.  The
    nnuma gate asks for 9 x 1 GiB from an 8-page extent and 257 x 4 KiB from a
    256-page extent; both must fail.

No C was added outside `src/tests`, and no C was added anywhere for this item.
`src/lib/nheap.nas` is the only pre-existing product file touched.

## Table contract (all words)

Header: magic `0x4E554D41`, version 1, range_count, cpu_count, node_count,
three reserved zero words.  Entries are contiguous and sorted:

```
range: base_lo, base_hi, size_lo, size_hi, kind, node, flags=0, reserved=0
cpu:   apic_id, cpu_id, node, flags        (cpu_id == index, apic ascending)
node:  node_id, mem_lo, mem_hi, cpu_count  (node ids ascending, sparse)
```

Kinds: 0 RAM, 1 reserved, 2 ACPI reclaim, 3 ACPI NVS, 4 MMIO, 5 hole.
Only kind 0 is usable; ACPI reclaim is deliberately conservative until a
separate reclaim policy exists.  All bases/sizes totals are `(lo,hi)`; the
parser rejects addresses/ends at or above 4 PiB (`hi >= 0x00100000`), zero-size
ranges, overlapping/unsorted ranges, duplicate/unsorted nodes, missing node
references, non-contiguous CPU ids, and unsorted APIC ids.

API: `nnuma_init`, `nnuma_range_count`, `nnuma_node_count`,
`nnuma_node_range`, `nnuma_kind_class`, `nnuma_kind_usable`,
`nnuma_range_get`, `nnuma_phys_node`, `nnuma_apic_node`, `nnuma_cpu_info`,
`nnuma_node_total` (8-word result: derived RAM bytes/ranges/CPUs plus declared
bytes/CPUs/id), `nnuma_verify`, and `nnuma_heap_add`.

## Proof map

The synthetic map is low RAM at 0 (512 MiB), reserved 512–768 MiB, hole
768 MiB–1 GiB, RAM 1–2 GiB, MMIO at 3.75 GiB, ACPI reclaim/NVS above it, and
RAM from 5 GiB with size 8 GiB + 3 MiB.  Nodes are 0 and 2 (sparse).

The gate proves:

- `nnuma_verify` accepts the map only when every declared node total and CPU
  count equals the derived sum over kind-0 ranges / CPU entries.
- Node count = 2, node id range = 0..2, range count = 8.
- `nnuma_range_get` returns the 5 GiB base as `(0x40000000, 1)` and its
  8 GiB + 3 MiB size as `(0x00300000, 2)`; the end is 13 GiB + 3 MiB.
- `nnuma_phys_node` maps 0, 511 MiB, 1 GiB, and the last byte of 2 GiB to
  node 0; 5 GiB and 13 GiB + 3 MiB − 1 to node 2.  Reserved, hole, MMIO,
  both ACPI kinds, the 4 GiB gap, and the exclusive end all fail.
- `nnuma_apic_node` maps APIC 0/2 to node 0, APIC 16/18/256 to node 2, and
  rejects 1 and 257.  APIC 256 proves ids are not 8-bit-truncated.  APIC 18
  is flagged offline in the CPU entry but still maps, as SRAT topology
  requires.
- `nnuma_heap_add` yields exactly:
  - node 0: 1 x 1 GiB, 256 x 2 MiB, 0 x 4 KiB;
  - node 2: 8 x 1 GiB, 1 x 2 MiB, 256 x 4 KiB;
  - node 1 (absent): zero everywhere.
  A heap with only two node slots is rejected before any descriptor is used
  (pre-scan), proving no partial map.
- A per-node allocation from node 2 returns a 64-bit base `0x00000001_40000000`
  (5 GiB); a 4 KiB allocation returns `0x00000003_40200000`
  (13 GiB + 2 MiB); node 0's 2 MiB allocation starts at 0.
- The 2 MiB class is exhausted with exactly 256 successes (last base
  510 MiB) and the 257th fails.  The 1 GiB class is exhausted with exactly 8
  successes (last base 12 GiB) and the 9th fails.  The 4 KiB class is
  exhausted with exactly 256 successes (last base `0x00000003_402FF000`) and
  the 257th fails.  Therefore the reserved+hole span (768 MiB) and the
  MMIO+ACPI spans were never added to any class and can never be allocated.
- The untouched classes remain: node 0 still has its 1 GiB page, node 2 its
  2 MiB page, which proves classes and nodes are not cross-contaminated.

## Gate transcript

```
$ sh tools/nheap_gate.sh
nheap: PASS (1 TiB/512 GiB nodes, 1 GiB split/free/reuse, 4 KiB/2 MiB classes, 64-bit bases, stats)
$ sh tools/nnuma_gate.sh
nnuma: PASS (sparse nodes 0/2, 5 GiB bases, holes/reserved/ACPI/MMIO skipped, APIC->node, per-node 4K/2M/1G heap stats + exhaustive allocation)
```

The guest serial output is exactly `O`; the lines above are the shell gate
status.  The test runs in 113,497 guest steps, deterministic across reruns.

## Regression

`tools/nheap_gate.sh` passes after the scratch relocation and the extent-fit
comparison fix.  No other gate was touched.  `git status` additionally shows
untracked F2 (`nansched_*`) files from the other agent; they were not read or
modified.

## Frontier ideas

1. **NUMA-aware model/KV placement.**  Weights are shared read-only objects and
   replicated per node on demand; KV slabs are bound to the owning agent's
   home node.  `nnuma_node_total` and `nnuma_phys_node` give the placement
   layer exact free/total and address ownership without host pointers.  The
   next step is a per-node KV-slab cap with migration accounting.
2. **Hugepage compaction.**  The allocator never coalesces.  A compactor can
   scan 4 KiB extents per node, verify free ranges with `nnuma_phys_node`,
   and rebuild 2 MiB/1 GiB extents; the per-class stats already expose the
   fragmentation signal.  This matters for 70B-class weight arenas where 1 GiB
   leaves avoid 32 MiB of page tables per 4 PiB map.
3. **CXL / memory tiering.**  Extend the kind enum with CXL volatile and
   persistent memory and add a per-node latency/bandwidth tier.  `nheap` then
   prefers local DRAM for KV and falls back to CXL with an explicit migration
   policy, while `nnuma_verify` keeps the tier map honest.
4. **Remote-memory hints.**  Parse SRAT distance and HMAT latency/bandwidth
   entries into an `(node,node)` matrix; the scheduler can then choose
   `home_node`, steal targets and remote-allocation hints.  A simple first
   policy is "local first, nearest node on OOM, never remote for 1 GiB
   weights unless the node pair is directly connected".

## Import addendum (2026-12-03)

The first post-ABI64 master item closed the gap between the synthetic table and
real firmware data.  Three import paths now target the same word table:

- **Decoded dump, awk.**  `tools/nnuma_import.awk` reads
  `src/tests/nnuma_qemu_dump.txt` (E820, SRATMEM, SRATCPU, MADTAPIC), maps
  E820 types to nnuma kinds, assigns SRAT nodes, sorts APIC ids, derives node
  RAM totals/CPU counts and emits the table.  `tools/nnuma_import_gate.sh`
  normalizes both maps to decimal words, requires `cmp` equality with the
  synthetic map, then runs every `nnuma_test` proof point against the imported
  table.
- **Decoded dump, pure NaN.**  `src/lib/nnuma_import.nas` consumes the same
  fields as guest words and builds the table in-guest.  It checks ranges/APIC
  order/MADT subset, derives totals, and is gated by
  `tools/nnuma_nan_import_gate.sh` (exact `O`).
- **Raw ACPI bytes, pure NaN.**  `src/lib/nnuma_acpi.nas` validates an RSDP
  (revision 0 or 2), walks RSDT/XSDT, locates SRAT and MADT, validates their
  checksums/lengths, decodes SRAT type 0/1/2 and MADT type 0/9 entries into the
  decoded dump, then calls `nnuma_import`.

The raw path is exercised by a byte-exact fixture generated from the decoded
dump (`src/lib/acpi_fixture.nas` via `tools/acpi_nan.sh` -> `src/tests/acpi_fixture.nas`): RSDP v2 with
XSDT+RSDT, RSDP v0 with RSDT only, an intentionally bad RSDP checksum, and
x2APIC id 256 encoded as MADT type 9 / SRAT type 2.  The test builds through
both roots, requires both tables to be word-identical to `nnuma_map.nas`, then
runs `nnuma_init`/`nnuma_verify`.  It also flips the SRAT checksum byte and
requires the build to fail, then restores it.

Gate transcripts:

```
$ sh tools/nnuma_import_gate.sh
nnuma_import: PASS (E820+SRAT/MADT dump reproduces the synthetic map; all nnuma proof points)
$ sh tools/nnuma_nan_import_gate.sh
nnuma_nan_import: PASS (pure-NaN E820/SRAT/MADT builder -> word-identical nnuma table)
$ sh tools/nnuma_acpi_gate.sh
nnuma_acpi: PASS (RSDP/XSDT/RSDT/SRAT/MADT bytes -> word-identical nnuma table)
$ sh tools/nnuma_gate.sh
nnuma: PASS (sparse nodes 0/2, 5 GiB bases, holes/reserved/ACPI/MMIO skipped, APIC->node, per-node 4K/2M/1G heap stats + exhaustive allocation)
```

The raw importer rejects tables above 4 GiB, requires strictly ascending SRAT
APIC ids, rejects missing SRAT/MADT, and keeps disabled SRAT CPUs (topology,
not scheduling policy).  Firmware acquisition of E820 (INT 15h E820) and the
RSDP search window belong to the boot layer; the library takes the E820 array
and RSDP address, and `nnuma_acpi_find` scans 16-byte aligned candidates.

Frontier: the next master item is SRAT distance/SLIT + HMAT latency/bandwidth
into a node-distance API for `nansched` affinity hints and `nheap` remote
fallback.  The decoded dump format has room for a `SLIT` matrix and `HMAT`
bands; the raw front end only needs XSDT child lookup by signature, which is
already factored.

## Distance addendum (2026-12-03)

The next master item added optional SLIT/HMAT sections to the same table
(version 1, header +5 flags, +6 SLIT offset, +7 HMAT offset).  The raw ACPI
front end now finds `SLIT` and `HMAT` in the XSDT/RSDT, validates lengths and
checksums, decodes SLLBI type 1 entries (32-byte header, initiator/target PD
lists, 2-byte matrix values), multiplies by the 64-bit entry base unit and
densifies the matrix over the SLIT localities.  Read entries outrank access
entries outrank write entries; later equal-priority entries win.  Unreachable
(`0xFFFF`) becomes the pair `0xFFFFFFFF:0xFFFFFFFF`.  HMAT requires SLIT and at
least one memory-hierarchy SLLBI entry.

API additions:

- `nnuma_distance(ctx, from, to)` — SLIT distance or -1.
- `nnuma_hmat_get(ctx, init, target, out)` — latency in ps and bandwidth in
  MB/s as `(lo,hi)` pairs.
- `nnuma_nearest(ctx, home, mask_lo, mask_hi)` — nearest declared node,
  skipping undeclared ids and unreachable entries.
- `nnuma_node_cpu_mask(ctx, node)` — 32-bit mask over nnuma `cpu_id`s, ready
  for `nsched_affinity`.

The extended fixture is the base QEMU dump plus `nnuma_slit_dump.txt`
(concatenated), so the base fixture and `nnuma_acpi_gate` are unchanged.  The
extended gate output is exactly `O`:

```
$ sh tools/nnuma_slit_gate.sh
nnuma_slit: PASS (SLIT distances + HMAT latency/bandwidth, nearest-node hints, nheap remote fallback)
```

Proof points: base words 8..99 still equal `nnuma_map.nas`; flags/offsets
3/100/110; SLIT 10/20/255; HMAT (0,0)=10000 ps/102400 MB/s,
(0,2)=20000/51200, missing locality unreachable; access entries at 99/7 do
not override read entries; CPU masks 0x3 and 0x1C; nearest ignores node 1;
node 0's second 1 GiB allocation fails, `nnuma_nearest` returns node 2, and
the node-2 allocation succeeds.

Remaining: put a node id on each scheduler task and make `nsched_steal`
distance-aware (the hint APIs are already available).  CXL/PMEM tiers stay a
separate item.

## nheap counters/compaction addendum (2026-12-03)

The next master item added two independent nheap features.

Counters (`nheap.nas`):

- `nheap_counters(ctx, block, nodes)` points ctx+7 at a caller-supplied
  `6*nodes` word block and zeroes it.  Disabled when block=0 (the default).
- Per node: free bytes, used bytes, and high-water used bytes, each 64-bit.
- `nheap_add` adds free and raises high-water; `nheap_alloc` moves bytes from
  free to used and raises high-water; `nheap_free` moves bytes back.  The
  three paths share one `nh_cnt_update` helper; no behavior changes when
  counters are disabled.
- `nheap_counter_get(ctx, node, out)` returns free/used/high-water.

Compaction (`nheap_compact.nas`):

- `nheap_compact(ctx, node)` drains the node's 4K/2M/1G free lists into a
  128-entry table, sorts by 64-bit base, merges adjacent extents, then
  re-partitions each run into aligned 1G/2M/4K chunks.  It promotes at most
  one 1G and one 2M chunk per merged run per call (bounded output table);
  repeated calls promote more.
- Descriptors are reused from the drained lists; extra descriptors are
  allocated only when promotion creates more chunks than the node had
  extents.  No descriptors cross nodes, and only the requested node's lists
  are reset/relinked.
- Free/used/high-water counters are unchanged because compaction only
  rearranges free extents.
- Temporary storage is 0x7A00..0x7FFF, below nnuma's 0x8000 scratch.

Gate outputs:

```
$ sh tools/nheap_counter_gate.sh
nheap_counter: PASS (16 MiB/2 GiB nodes, exact free/used/high-water, disable path)
$ sh tools/nheap_compact_gate.sh
nheap_compact: PASS (fragmented 4K -> 2M, 2M -> 1G, no cross-node merge, counters preserved)
```

Proof points: 16 MiB/2 GiB adds give exact free bytes; 4K/8-page allocations,
a free, and the peak-used value match exactly; disabling counters makes
`nheap_counter_get` fail while allocation still works.  Eight adjacent
64-page 4K extents on node 0 become one 2M page and a 2M allocation succeeds;
node 1's 4K extents are untouched until node 1 is compacted; eight adjacent
64-page 2M extents plus node 1's 4K run become one 1G page and one 2M page, and
the 1G allocation succeeds; node 0 free is 0 and node 1 free is 2 MiB after
both allocations.

The next nnuma item is CXL/PMEM and ACPI-reclaim tiers.

## Tier addendum (2026-12-03)

CXL/PMEM and ACPI-reclaim tiering:

- Range flags bits 0..3 now hold the tier: 0 DRAM, 1 CXL, 2 PMEM, 3 ACPI
  reclaim.  `nnuma_init` accepts only these bits; the kind remains orthogonal
  (reclaim is kind 2, DRAM/CXL/PMEM are kind 0).
- `nnuma_range_tier(ctx,index)` returns the tier.
- `nnuma_heap_add_tier(ctx,heap,tier)` feeds only ranges at that tier.  Tier 3
  targets kind-2 ACPI reclaim, so reclaim is opt-in by calling that tier
  explicitly.  The default `nnuma_heap_add` still feeds every kind-0 range
  (all DRAM/CXL/PMEM tiers) and never reclaim.
- `ntier_demote(from_heap,to_heap,src_lo,src_hi,out)` allocates one 2 MiB page
  on node 0 from the destination tier, copies the first 4 KiB, frees the
  source 2 MiB page, and returns the new base.  It requires 32-bit guest byte
  addresses; a full 2 MiB copy can reuse the same loop with count 0x80000.

The gate uses four 2 MiB ranges at 2 MiB-aligned bases:

```
DRAM    kind 0 tier 0   0x00200000
CXL     kind 0 tier 1   0x00600000
PMEM    kind 0 tier 2   0x00A00000
reclaim kind 2 tier 3   0x00E00000
```

Proof:

- four per-tier heaps each get exactly one 2 MiB page; a default heap gets
  all three kind-0 ranges (3 pages) and no reclaim;
- a 64-byte pattern written into a DRAM 2 MiB page survives
  DRAM->CXL->PMEM->reclaim demotion, with the source heap returning to one
  free 2 MiB page after each hop and the destination becoming full;
- the final reclaim heap has zero free 2 MiB pages, proving the opt-in path
  allocated and holds the page.

```
$ sh tools/ntier_gate.sh
ntier: PASS (tier map, opt-in ACPI reclaim, DRAM->CXL->PMEM->reclaim demotion, pattern intact)
```

The next open master item is the `(smpblock)` per-core block-cache extension;
the later `(ncscale)` item folds SRAT/SLIT node/distance hints into
`ncs_init`/`ncs_index`.

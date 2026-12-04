# nnuma SLIT/HMAT distance and remote fallback plan

Status: implemented and gated.  Master item: "Add SRAT distance and HMAT
latency/bandwidth entries plus a node-distance API; feed nansched affinity
hints and nheap remote fallback."

## Table extension

The base `nnuma` table keeps version 1 and its existing layout.  Previously
reserved header words now carry optional extensions:

```
+5 flags   bit0 = SLIT section present, bit1 = HMAT section present
+6 SLIT word offset from the table base (0 when absent)
+7 HMAT word offset from the table base (0 when absent)
```

`nnuma_init` accepts zero flags/offsets (the old synthetic map) and validates
the extension ordering when present.  Both sections live after the node
entries; the base section stays word-identical.

SLIT section:

```
+0      N (number of localities, 1..64)
+1..N*N distance words, row-major, one distance per word
```

HMAT section:

```
+0      N (same dimension as SLIT)
+1..    N*N records of 5 words:
        latency_lo, latency_hi, bandwidth_lo, bandwidth_hi, quality
```

Latency is in picoseconds and bandwidth in MB/s, already multiplied by the
HMAT `EntryBaseUnit`.  The pair `0xFFFFFFFF:0xFFFFFFFF` means unreachable;
`0:0` means unknown.  The quality word stores two 2-bit fields (latency,
bandwidth) used while merging HMAT SLLBI entries: read beats access beats
write, and later equal-priority entries win.

## Raw ACPI parsing

`nnuma_acpi.nas` now also looks for `SLIT` and `HMAT` in the XSDT/RSDT after
SRAT/MADT.  Both are optional, but HMAT requires SLIT because the HMAT matrix
is densified over the SLIT localities.  Validation:

- SLIT header length `>= 44 + N*N`, `N <= 64`.
- HMAT header length `>= 40`; entries start at byte 40 with a 2-byte type and
  4-byte length.
- Type 1 SLLBI: flags hierarchy 0 only; data type 0..5; base unit high word 0;
  `length >= 32 + 4*s + 4*t + 2*s*t`; initiator/target PDs `< N`.
- Type 0 memory proximity attributes and type 2 cache entries are skipped.
- At least one usable memory SLLBI entry is required when HMAT is present.

The output table capacity is now an explicit argument (`r6`); the builder
checks the conservative base size before `nnuma_import` and the exact extension
end before writing.

## API

```
nnuma_distance(ctx, from, to)          -> distance or -1
nnuma_hmat_get(ctx, init, target, out) -> 0/-1, out[0..1]=ps, out[2..3]=MB/s
nnuma_nearest(ctx, home, mask_lo, mask_hi) -> nearest declared node or -1
nnuma_node_cpu_mask(ctx, node)         -> 32-bit nnuma cpu_id mask or -1
```

`nnuma_nearest` filters candidates to node ids actually declared in the nnuma
node table (SLIT may describe CPU/IO localities without memory), skips
unreachable (255) entries, breaks ties to the lowest node id, and falls back
to the first declared mask bit when SLIT is absent.  `nnuma_node_cpu_mask` is
directly usable as the affinity mask for `nsched_affinity`/`nsched_task_add`.

## Gate

`tools/nnuma_slit_gate.sh` concatenates the base QEMU dump with
`src/tests/nnuma_slit_dump.txt`, generates the extended ACPI fixture, and runs
`src/tests/nnuma_slit_test.nas`:

- base section (ranges, CPUs, nodes) still equals `nnuma_map.nas`;
- header flags 3, SLIT offset 100, HMAT offset 110, the table parses and
  `nnuma_verify` passes;
- selected SLIT distances: 10 local, 20 remote, 255 unreachable;
- HMAT read latency/bandwidth are 10000 ps / 102400 MB/s local and
  20000 ps / 51200 MB/s remote; later access-latency/bandwidth entries do not
  override them; the missing locality returns the unreachable pair;
- `nnuma_node_cpu_mask` returns 0x3 for node 0 and 0x1C for node 2;
- `nnuma_nearest` honors the mask, skips undeclared node 1 and unreachable
  entries;
- node 0 has one 1 GiB page; after it is exhausted, the nearest-node hint picks
  node 2 and the 1 GiB allocation succeeds there (nheap remote fallback).

The base ACPI gate remains unchanged and green; the extended test is the only
new gate.

## Remaining work

The scheduler-side policy can consume the new hint APIs without another table
change.  A later `(nansched)` slice can store a node id in each task, call
`nnuma_node_cpu_mask`/`nnuma_nearest` when affinity is widened, and make
`nsched_steal` prefer same-node victims.  CXL/PMEM tiers and the nheap
fragmentation counters remain separate master items.

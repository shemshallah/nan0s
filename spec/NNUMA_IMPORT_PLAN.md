# nnuma real firmware import plan

Status: `[~]` first open master-list item after ABI64 pointers.  The decoded
E820 + SRAT/MADT dump importer and its differential gate are implemented:
`tools/nnuma_import.awk` builds the nnuma word table from
`src/tests/nnuma_qemu_dump.txt`, and `tools/nnuma_import_gate.sh` proves the
result is word-identical to the synthetic map and passes every `nnuma_test`
proof point.  The same builder is implemented in pure NaN
(`src/lib/nnuma_import.nas`) and gated by `nnuma_nan_import_gate`; it consumes
decoded E820 + SRAT memory/CPU + MADT words, assigns nodes, derives totals and
produces a word-identical table.  Raw ACPI RSDP/XSDT/SRAT/MADT byte parsing
remains.

## Inputs

A QEMU/SeaBIOS fixture is stored as a compact text dump (the same fields an
`acpidump`/`e820` dump exposes):

```
E820 <count>
<base_hi> <base_lo> <len_hi> <len_lo> <type>
SRATMEM <count>
<base_hi> <base_lo> <len_hi> <len_lo> <node> <flags>
SRATCPU <count>
<apic_id> <node> <flags>
MADTAPIC <count>
<apic_id>
```

The parser also accepts the raw ACPI form once the fixture path is gated:
RSDP (`RSD PTR `), XSDT (`XSDT`), SRAT (`SRAT`) and MADT (`APIC`) tables with
byte checksums, 8-byte XSDT entries, SRAT memory-affinity entries (type 1,
40 bytes), SRAT x2APIC entries (type 2, 24 bytes), and MADT local/x2APIC
entries (types 0 and 9).

## E820 kind mapping

```
1 usable            -> NN_KIND_RAM      (0)
2 reserved          -> NN_KIND_RES      (1)
3 ACPI reclaim      -> NN_KIND_ACPI_R   (2)
4 ACPI NVS          -> NN_KIND_ACPI_N   (3)
5 bad memory        -> NN_KIND_HOLE     (5)
6+ / unknown        -> NN_KIND_MMIO     (4)
```

Ranges stay in ascending base order; overlap/zero-length entries are rejected.

## Node assignment

For each E820 RAM entry, intersect with the enabled SRAT memory-affinity
entries.  A fixture keeps E820 RAM entries wholly inside one SRAT range; the
parser splits an entry if a later fixture crosses nodes.  The node id comes
from the SRAT proximity domain (low 32 bits).  Non-RAM E820 kinds keep the
node of the containing SRAT range, or 0 when no SRAT range covers them.

CPUs come from SRAT processor/x2APIC entries, deduplicated by APIC id and
sorted ascending.  MADT entries must be a subset of the SRAT APIC set.  The
node cpu counts are derived from the CPU table; node memory totals and range
counts are derived from the final range table.

## Table construction

1. Validate every ACPI checksum and length before reading an entry.
2. Parse E820 into a temporary range list.
3. Parse SRAT memory affinity and assign nodes; split on affinity boundaries.
4. Parse SRAT/MADT CPU affinity; sort by APIC id.
5. Emit the `nnuma` header, 8-word range entries, 4-word CPU entries and
   4-word node entries with derived totals.
6. Call `nnuma_init` and `nnuma_verify` on both the imported and synthetic
   tables.

## Implemented first slice

- `src/tests/nnuma_qemu_dump.txt`: QEMU/SeaBIOS-style E820 + SRAT memory/CPU +
  MADT APIC decoded dump.
- `tools/nnuma_import.awk`: kind mapping, SRAT node assignment, CPU sort,
  derived node totals, table emission.
- `tools/nnuma_import_gate.sh`: regenerates the table, normalizes both maps to
  decimal words, requires exact equality with the synthetic map, then runs the
  full `nnuma_test` proof points against the imported table.

## Differential gate

`tools/nnuma_import_gate.sh`:

- generates `nnuma_imported.nas` from the fixture with an awk importer;
- assembles the existing `nnuma_test.nas` proof points against the imported
  map (`nnuma_import_test.nas`) and requires the same `O` marker;
- compares the imported word table against the synthetic `map` table from
  `nnuma_test.nas` (same ranges, CPUs, nodes and declared totals);
- fails on checksum, overlap, sparse-node, APIC-order or heap-partition
  mismatch.

The first slice covers E820 + SRAT memory affinity + SRAT/MADT CPU affinity.
SLIT distance/HMAT latency and CXL/PMEM tiers are the following master-list
items.

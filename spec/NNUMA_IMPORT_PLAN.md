# nnuma real firmware import plan

Status: `[x]` done and gated.  Three importer paths build the same `nnuma`
word table:

- `tools/nnuma_import.awk` from the decoded QEMU/SeaBIOS text dump;
- `src/lib/nnuma_import.nas` in pure NaN from decoded E820/SRAT/MADT words;
- `src/lib/nnuma_acpi.nas` in pure NaN from raw ACPI bytes
  (RSDP -> XSDT/RSDT -> SRAT/MADT) plus the boot E820 array.

Each path is proved word-identical to the synthetic map, and the raw path also
runs `nnuma_init`/`nnuma_verify` on the imported table.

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

The raw front end (`nnuma_acpi.nas`) consumes byte tables:

- RSDP revision 0 (RSDT) or revision 2 (XSDT, RSDT fallback), with the
  20-byte and full-length checksums;
- RSDT/XSDT headers and 4-byte/8-byte entries (tables above 4 GiB rejected);
- SRAT type 0 memory affinity (40 bytes), type 1 local APIC (16 bytes) and
  type 2 x2APIC (24 bytes);
- MADT type 0 local APIC (8 bytes) and type 9 x2APIC (16 bytes).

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

For each E820 entry, find the first SRAT memory-affinity range that wholly
contains it (64-bit base/end checks).  The node id comes from the SRAT
proximity domain (low 32 bits).  Non-RAM E820 kinds keep the node of the
containing SRAT range, or 0 when no SRAT range covers them.  A crossing entry
is rejected rather than silently split; real QEMU/SeaBIOS tables keep E820
entries inside one node range.

CPUs come from SRAT processor/x2APIC entries in table order; ids must be
strictly ascending (the importer rejects duplicates or out-of-order entries,
matching firmware practice).  MADT entries must be a subset of the SRAT APIC
set.  Node CPU counts are derived from the CPU table; node memory totals and
range counts are derived from the final range table.

## Table construction

1. Validate every ACPI checksum and length before reading an entry.
2. Parse E820 into a temporary range list.
3. Parse SRAT memory affinity and assign nodes by containment.
4. Parse SRAT/MADT CPU affinity; require ascending APIC ids.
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

## Raw ACPI front end

- `src/lib/acpi_fixture.nas` + `tools/acpi_nan.sh` generate a byte-exact fixture from the decoded
  dump: E820 words, RSDP v2 + v0 + bad-checksum v0, RSDT, XSDT, SRAT and MADT,
  with computed lengths and checksums.
- `src/tests/acpi_fixture.nas` is the committed generated fixture; the gate
  regenerates it and fails if it is stale.
- `src/tests/nnuma_acpi_test.nas` finds the good RSDP, rejects the bad one,
  rejects a corrupted SRAT checksum, builds through both XSDT and RSDT, and
  requires both tables to be word-identical to the synthetic map before
  `nnuma_init`/`nnuma_verify`.
- `tools/nnuma_acpi_gate.sh` assembles and runs the proof.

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

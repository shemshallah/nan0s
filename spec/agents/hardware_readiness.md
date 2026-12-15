# hardware_readiness — truthful CPU/memory capability manifest

Status: implemented and gated (2026-12-04).

Files:

- `tools/hardware_readiness.sh` — probes arch, cores, RAM, LA57, AVX2,
  AVX-512F, AMX, NUMA nodes, IOMMU, 1 GiB hugepages and QEMU; prints a
  PASS/FAIL table and `OVERALL: FRONTIER-READY` or `NOT READY`.
- `tools/hardware_readiness_gate.sh` — validates the report fields and that
  `--require` fails closed on a prototype host.

Current host report:

```
arch=aarch64 cores=8 ram=3.4GiB numa=1 iommu=no qemu=yes
OVERALL: NOT READY (10 checks fail; prototype/QEMU evidence only)
```

This is intentional.  It stops the project from citing QEMU/simulation gates
as production hardware claims.  On a real x86-64 host with >=64 cores,
>=1 TiB RAM, LA57, AVX-512/AMX, NUMA >=2, IOMMU and 1 GiB hugepages, the same
script prints `FRONTIER-READY` and `--require` exits 0.

## Frontier ideas

1. Emit the manifest as JSON and embed it in the signed product image, so
   every build records the exact hardware/ISA it was validated on.
2. Add a QEMU capability probe (`-cpu max` features) as a separate row; never
   mix it with the host row.
3. Add benchmark fields (memory bandwidth, tokens/s) only after
   `nbench_gate` runs on the named host.

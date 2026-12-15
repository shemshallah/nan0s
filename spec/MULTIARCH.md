# CPU-architecture portability

Status: one guest code stream now boots the i386 product image and the native
x86-64 GUI image to `GUI READY`, and the universal image reaches
`NANIX SHELL READY` on i386/x64/A64 from the same guest (see
`UNIVERSAL_IMAGE.md`).  Multiple images remain because the native core and
boot shim are ISA specific, not because the guest differs.  The A64 core
boots the product guest (GUI completion is throughput-bound); RV64 has a
bring-up core passing the portable test but no product image yet.

## Layers

| Layer | Portable? | Current x86 image | Current x64 image |
| --- | --- | --- | --- |
| Guest `.nan` word code | yes | `gui_sched_boot` 583,581 words | same code; one policy word patched |
| Per-image core policy | yes | word `0x2F8` = 2 (IRQ, native glyph) | word `0x2F8` = 3 (i8042 poll, native glyph) |
| Native core | no | `src/native/nan16_x86.nan` | `src/native/nan16_x64.nan` |
| Boot/firmware | no | 512-byte BIOS boot + 64 KiB kernel | long-mode boot + 64 KiB kernel |
| Storage image | policy | 16,777,216 bytes, NPAF snapshot at LBA 16384 | 16,777,216 bytes, NPAF snapshot at LBA 16384 |
| Manifest/signature | per image | native signer | native signer |

The guest source is the same file.  The only former build-time differences
were `NATIVE64_PS2_POLL` and `GUI_TERM_FAST`; they are now one config word
loaded at boot:

- bit 0: polled i8042 keyboard (x64) vs KEYQ IRQ transport (x86)
- bit 1: native 7x11 glyph draw (both i386 and x64 now use the fast glyph
  path; browser x86 also uses it)

`tools/guest_cfg.sh` patches only that word for an image.  Both emitted word
streams have the same 583,581 instructions; x86-policy and x64-policy image
differ in that one data word.  `build_wasm64.sh` writes core policy 3;
`build.sh` uses the default 2.

## Why not one flat image yet

The guest is portable, but the boot path and native core are not:

- the 512-byte boot sector, kernel window and manifest layout are built around
  one core;
- x86 boots via BIOS, x64 enters long mode; their loader code differs;
- both images now reserve 16 MiB for the NPAF snapshot at LBA 16384;
- the manifest signatures currently cover one core at fixed LBAs.

A true universal x86/x64 image needs a small selector/container:

1. a 512-byte early loader that probes long mode;
2. both core kernels at fixed offsets;
3. one shared guest word stream plus a per-image policy word;
4. a container manifest that signs both cores and records the selected core;
5. 16 MiB padding for the common NPAF snapshot.

This is a boot-loader and manifest change, not a guest change.  It is the
next multi-arch step after the shared guest.

## Target matrix

| Target | Native core | Boot/firmware | Status |
| --- | --- | --- | --- |
| i386 | `nan16_x86.nan` | BIOS sector + 64 KiB kernel | implemented; policy 2 |
| x86_64 | `nan16_x64.nan` | long-mode sector + 64 KiB kernel | implemented; policy 3 |
| rv64 | `kan16_rv.S` (bring-up subset) | RISC-V M-mode `-M virt` shim in the core blob | passes the portable `a64_test` (checks 1-23, `rv64_core_gate`); product op surface (ports/SVC/FB/timer/vec/FP) still pending; `build_arch.sh rv64` emits the bring-up blob |
| a64 | `kan16_a64.xa64` (core exists) | AArch64 `-M virt` PL011 shim | CPUID, RDTSC, KABI ports, SVC/SVCRET, LDS/STS, DIV/MOD, FLIP/LSTEP, FEXP/FTANH/FLOG, a 1M-word copy, virtio-blk ATA emulation (a64_storage_gate PASS), KABI CAS/fetch-add/fence using real `ldaxr`/`stlxr` exclusive loops plus `dmb ish`, PSCI multi-AP startup with count/bitmap ports (`a64_smp_gate` -smp 1/2/4), and the NANMAN1 SHA-256 boot manifest (`a64_manifest_gate`). The universal product image boots to `NANIX SHELL READY` and `N64 OK`; A64 GUI completion is throughput-bound (see UNIVERSAL_IMAGE.md) |

`tools/build_arch.sh i386|x64` builds the implemented images from the one
guest.  `rv64`/`a64` return an explicit blocked status rather than emitting a
fake image.  A new core must first pass the portable core self-test
(`src/tests/a64_test.nas`) and then the same guest/manifest/storage gates as
i386/x64.

## Cohesive contract

All images must use the same logical layout even when the physical loader
differs:

- same guest code word stream and policy word `0x2F8`;
- same signed manifest at LBA 120 and anchor at LBA 128;
- same guest start at LBA 129;
- same 16 MiB image with the NPAF snapshot at LBA 16384;
- same keyboard/glyph policy bits, with only the transport implemented by the
  per-arch core/boot adapter;
- per-arch boot shim and native core are the only architecture-specific
  executable bytes.

Recommended artifact contract:

    shared guest .nan
      + core-<arch> + boot-<arch>
      + one policy word
      + common manifest/anchor/storage geometry

This is the cohesive system rule: different CPU adapters, one OS contract.

## Core parity (2026-12-10)

- `isa_parity_gate`: `a64_test.nas` serial is identical on C, native i386,
  native x86-64 and native A64.
- `fmath_gate`: FEXP/FLOG are bit-identical to the C oracle on native i386
  and x64; FTANH differs by at most 1 ulp on those fixed inputs.  A64 also
  matches C after the `fmov s0,w17` encoding fix in `h_flog`.
- `nan_lattice_native_gate`: FLIP/LSTEP agree on C, i386, x64, A64 and n16i.
- `n16i_native_gate`: n16i runs the lattice matrix on native i386/x64; the
  retired S1 harness is no longer in the acceptance path.
- Missing native x86 ops are now only the wider platform surface that has a
  per-arch implementation (ATA/virtio, framebuffer, keyboard on A64).
- Memory/CPU native gates are green: `nheap_gate` (1 TiB/512 GiB nodes),
  `nheap_compact_gate`, `mem64_gate`/`mem64_high_gate` (5-level, 4 PiB),
  `nnuma_gate`, `a64_mem_gate`, `a64_timer_gate`, `native_ap_gate` (i386/x64
  1/2/4 CPUs) and `nansmp_native_gate`.
- NANIX shell: the pre-spawn heap loop was replaced with a single `mm_top`
  range add (the per-entry loop did not terminate).  The product guest now
  reaches the `D` marker; the next blocker is the desktop spawn path.  Native
  shell parity is still blocked, and existing `nixsh_*` gates still drive the
  retired S1 runner.

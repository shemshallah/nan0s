# CPU-architecture portability

Status: one guest code stream now boots the i386 product image and the native
x86-64 GUI image.  Multiple images remain because the native core and boot
shim are ISA specific, not because the guest differs.  The A64 core artifact
exists but its product boot adapter is incomplete; RV64 has only a smoke blob
and no native core yet, so no RV64 image is claimed.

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
| rv64 | `kan16_rv` (missing) | RISC-V M-mode `-M virt` shim (planned) | blocked; only `riscv/draft/rv64_smoke.hex` |
| a64 | `kan16_a64.xa64` (core exists) | AArch64 `-M virt` PL011 shim | CPUID, RDTSC, KABI ports, SVC/SVCRET, LDS/STS, DIV/MOD and a 1M-word copy; portable gates PASS and nansched_test runs. FTANH/FLOG, ATA/virtio storage, framebuffer and keyboard remain |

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

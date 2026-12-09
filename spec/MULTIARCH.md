# CPU-architecture portability

Status: one guest code stream now boots the shipped x86 image and the native
x86-64 GUI image.  Multiple images remain because the native core is ISA
specific, not because the guest differs.

## Layers

| Layer | Portable? | Current x86 image | Current x64 image |
| --- | --- | --- | --- |
| Guest `.nan` word code | yes | `gui_sched_boot` 583,579 words | same code; one policy word patched |
| Per-image core policy | yes | word `0x2F8` = 0 (IRQ, per-pixel glyph) | word `0x2F8` = 3 (i8042 poll, native glyph) |
| Native core | no | `src/native/nan16_x86.nan` | `src/native/nan16_x64.nan` |
| Boot/firmware | no | 512-byte BIOS boot + 64 KiB kernel | long-mode boot + 64 KiB kernel |
| Storage image | policy | 4,734,976 bytes, no 16 MiB snapshot pad | 16,777,216 bytes, NPAF snapshot at LBA 16384 |
| Manifest/signature | per image | native signer | native signer |

The guest source is the same file.  The only former build-time differences
were `NATIVE64_PS2_POLL` and `GUI_TERM_FAST`; they are now one config word
loaded at boot:

- bit 0: polled i8042 keyboard (x64) vs KEYQ IRQ transport (x86)
- bit 1: native 7x11 glyph draw (both cores support it; x86 currently leaves
  it off to preserve the shipped image's per-pixel path)

`tools/guest_cfg.sh` patches only that word for an image.  Both emitted word
streams have the same 583,579 instructions; x86-policy and x64-policy image
differ in that one data word.  `build_wasm64.sh` writes core policy 3;
`build.sh` uses the default 0.

## Why not one flat image yet

The guest is portable, but the boot path and native core are not:

- the 512-byte boot sector, kernel window and manifest layout are built around
  one core;
- x86 boots via BIOS, x64 enters long mode; their loader code differs;
- the x64 image reserves 16 MiB for the NPAF snapshot, the shipped image does
  not;
- the manifest signatures currently cover one core at fixed LBAs.

A true universal x86/x64 image needs a small selector/container:

1. a 512-byte early loader that probes long mode;
2. both core kernels at fixed offsets;
3. one shared guest word stream plus a per-image policy word;
4. a container manifest that signs both cores and records the selected core;
5. 16 MiB padding for the common NPAF snapshot.

This is a boot-loader and manifest change, not a guest change.  It is the
next multi-arch step after the shared guest.

## Other architectures

`src/native/kan16_a64.xa64` is the existing A64 core artifact.  ARM64 needs
its own boot/firmware wrapper and image container; the guest `.nan` does not
change.  For ARM the practical product is another image in the build matrix,
not the same BIOS image.

Recommended artifact contract:

    shared guest .nan
      + core-x86.img / core-x64.img / core-a64.img
      + per-image policy word
      + per-firmware boot wrapper
      + signed manifest

This gives a universal system source and a small number of auditable images.

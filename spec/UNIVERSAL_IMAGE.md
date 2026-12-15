# One universal NaN system image

Goal: one artifact that every supported CPU can boot, carrying the same
NANIX + compiler/runtime guest.  CPU-specific bytes are reduced to a small
adapter table; the OS, C/C++ compiler and applications are one shared word
stream.

## The key split

There are three different things called "architecture":

1. **Guest ISA** — NaN16 words, one ABI, one image.  This is the architecture
   the system actually hosts.  It must be identical on every CPU.
2. **CPU adapter** — native core + boot shim + firmware entry.  This is the
   only per-CPU executable code: i386, x86-64, A64, RV64.
3. **Boot container** — one disk file with a table of adapters and one shared
   guest payload.  This is what gets published as `nan0s-universal.img`.

C++ lives in layer 1.  Put the C++ frontend/runtime in the guest (`ncc++`),
not in a per-CPU compiler.  Source files live in NaNFS; `ncc++` emits NaN16
words, so every CPU runs the same compiler and the same output.

## Container layout

Use a hybrid MBR + GPT disk image.  MBR boots BIOS x86; the EFI System
Partition holds UEFI loaders for x86-64, A64 and RV64.  All loaders read the
same shared guest from a fixed LBA range and verify the same manifest.

    LBA 0            hybrid MBR (BIOS x86 shim)
    LBA 1..           GPT (ESP + raw NaN partitions)
    ESP              /EFI/BOOT/BOOTX64.EFI
                     /EFI/BOOT/BOOTAA64.EFI
                     /EFI/BOOT/BOOTRISCV64.EFI
    NANADAPT         adapter table {isa, core_lba, core_len, boot_lba,
                     boot_len, entry, policy_word}
    NANGUEST         shared guest .nan words (identical SHA-256 on all CPUs)
    NANMAN           manifest: guest hash + each adapter hash + anchor
    NPAF             shared 16 MiB snapshot at the common LBA

For QEMU/direct-kernel development, the same adapter entries are exported as
standalone `core-<isa>.bin` / `boot-<isa>.bin` from the same build.

### Current universal product build

The working universal file is one flat 16 MiB image, not yet the hybrid MBR/GPT
target.  It carries the **real x86-64 product guest**:

    LBA 0       i386 signed window (boot + native core + manifest + anchor)
    LBA 129     shared product guest (585,593 words, 4,684,744 bytes)
    LBA 9279    x86-64 signed window
    LBA 9408    A64 native core blob
    LBA 9427    NANUNI1 header (magic, guest LBA 129, guest bytes, SHA, rows)

The x64 window LBA is `129 + ceil(guest_bytes/512)`; the A64 core and header
follow it.  The x86 windows use the existing product contract: the native core
loads the guest from LBA 129 and verifies the manifest before entering it.  The
same guest bytes are appended to the A64 core blob by the gate.  All three
targets reach `NANIX SHELL READY` from the one shared guest; i386 and x86-64
also reach `GUI READY`, while A64 stops after `N64 OK` for now.

The packer is `src/tools/uni_pack_prod.nas`; the guest is
`src/gui/gui_sched_boot.nas` with core policy word 3.  NANIX shell bring-up is
still the remaining product step inside that guest.

### Stage-1 experimental path

`src/boot/uniboot.nas` + `src/tools/uni_pack.nas` remain as the separate
NANUNI1 boot-policy experiment: a signed stage-1 manager reads a header, loads
a payload from LBA 640, verifies its SHA-256, and jumps.  That path is limited
to a 4096-word / 32 KiB payload and is not used by the product universal
image; it is retained for the header-signed boot work.

## Boot flow

1. Firmware starts the per-ISA shim (MBR, BOOTX64.EFI, BOOTAA64.EFI, ...).
2. The shim enters its native core from the per-arch window.
3. The native core loads the shared product guest from LBA 129 and verifies
   the boot, kernel and guest digests in its manifest.
4. The core enters the shared guest.  i386, x86-64 and A64 now run the same
   NaN16 word stream.

The stage-1 experimental path adds one extra step: the core enters a NaN boot
manager, which reads a header, loads a second payload, verifies its SHA-256,
then jumps to it.

Only firmware entry and the native core are native.  The product guest, the
compiler and the applications are one shared NaN word stream.

The manifest signs **one guest payload** and **all adapters**.  A machine only
needs its own adapter hash, but publishing all of them lets a single signed
artifact describe the complete fleet.

## Build flow

    build the shared product guest once   -> cfgpatch policy 3
    build i386 core/boot window           -> LBA 0
    build x64 core/boot window            -> after the guest
    build A64 core                        -> after the x64 window
    build the NANUNI1 header              -> after the A64 core
    pack with src/tools/uni_pack_prod.nas -> nan0s-universal.img

`tools/build_arch.sh` already produces per-arch images.  The universal build
adds one NaN packer, `src/tools/uni_pack_prod.nas`, and the dev launcher
`tools/uni_image_gate.sh`.  The launcher stages the two windows, the A64 core,
the shared guest, the header and four size words; the packer computes the
dynamic adapter LBAs and copies the guest to LBA 129.

## Gate

`uni_image_gate.sh` builds the product universal image and boots the same
shared guest on every available machine:

- i386: BIOS window at LBA 0
- x86-64: window after the shared guest, booted from a floppy extract
- A64: core from the image plus the same guest words
- RV64: once the core lands

It requires `NANIX SHELL READY` and `N64 OK` on all three, `GUI READY` on
i386/x86-64, and a flipped guest byte must print `!MAN` and never boot.
`ncc++` smoke output is the next acceptance addition.

## C++ in this model

`src/lib/ncc.nas` is already the guest compiler.  The C++ slices in
`spec/CPP_NAN.md` extend that one compiler:

- `extern "C"`, `constexpr`, `bool`, `nullptr`, C++ keyword spellings: seeded
- references, mangling/overloads, classes, templates, runtime, STL: next

Because `ncc++` is part of the shared guest, a C++ program is compiled and run
on any CPU with no host compiler and no per-arch compiler port.  The only
per-arch work is keeping the native core able to execute the NaN16 words the
compiler emits.  The C++ smoke guest is green on C and native x86-64; the full
ncc run on A64 is still slow/open.  The universal product image now carries the
real product guest and reaches `NANIX SHELL READY` on i386, x86-64 and A64.

## Status (2026-12-10)

Implemented:

- Universal product image: one 16 MiB file carries the **real product guest**
  (585,593 words, 4,684,744 bytes), the i386 window at LBA 0, the x86-64
  window after the guest, the A64 core, and a NANUNI1 header.  The packer is
  `src/tools/uni_pack_prod.nas`; it computes the dynamic adapter LBAs from the
  staged size words.  `uni_image_gate` boots the same guest on i386, x86-64 and
  A64; all three print `NANIX SHELL READY` (i386/x86-64 also `GUI READY`).  A
  flipped guest byte makes the native manifest verifier print `!MAN` and never
  boot.  PASS.
- The shared guest is `src/gui/gui_sched_boot.nas` with core policy word 3,
  identical bytes on every target.  The guest is built once, not per CPU.
- Stage-1 experiment: `src/boot/uniboot.nas` is the NaN-native boot manager
  that validates a NANUNI1 header, loads a second payload, verifies its
  SHA-256, and jumps.  It is covered by `src/tools/uni_pack.nas` and the
  earlier NANUNI1 gate path; its payload limit is 4096 words (32 KiB).
- A64 ATA/virtio fixes: the virtio request header now writes reserved/sector
  at `0x3004/0x3008/0x300C` (not `0x304/...`), and the ATA LBA registers
  preserve the other LBA bytes instead of masking them away.  The A64 core
  reads the product guest and its NPAF disk through virtio-blk.
- Boot fixes: `ns_config` received `r1=66` because the B marker clobbered
  NS_BASE before the call; printing before loading the arguments fixed the
  scheduler block.  A64 MEMQ reports `0x03800000` usable words instead of the
  address mask, A64 KABI CAS/fetch-add/fence use real `ldaxr`/`stlxr`
  exclusive loops plus `dmb ish` (gated by `a64_kabi`), the single-CPU F2
  binding probe runs, and trap entry normalizes `r0`.  These took the
  product guest to `NANIX SHELL READY` on all three targets; A64 multi-AP
  startup remains future work.
- The product guest now reaches `NANIX SHELL READY` on all three; i386 and
  x86-64 reach `GUI READY`.  The A64 GUI stop after `S` (snapshot saved) is
  root-caused and fixed: the guest's `ST r1,r0,@nfs_quiet` writes to a far
  label truncated to imm16 `0x2E78`, which overlaps `wm_zpush`'s MOVHI.
  Gold ST rewrites that word as a full class-10 word (payload 0/1), so
  executing it is a harmless BOOL.10 identity; the A64 core preserved the
  destination heads (class 15), making it BOOL.15 = constant -1, which
  poisoned r0 and derailed the desktop.  A64 `h_st`/`h_stb`/`h_sts` now
  write full class-10 words like gold (`putw` class 10 / `nan_mkword(..,10)`),
  gated by portable checks 19-23 in `a64_test.nas` (ST/STB/STS head rewrite)
  plus `a64_timer_stack_gate` (SVCRET stack-neutrality — the timer restore
  itself was already correct; disabling the timer did not unblock the GUI).
  With the fix the A64 desktop no longer corrupts r0.  The remaining
  A64 draw stall at stage `w` was three core bugs, all fixed: the
  CPUID result buffer overlapped the FB geometry state (moved to
  +0x3000), EXECN-generated code clobbered `x18` (FB/state base,
  now saved/restored around the call), and `h_fbfill`/`h_fbcopy`
  word stores faulted on unaligned guest dst offsets (byte-loop
  paths added).  A64 now reaches `GUI READY` in ~10 s (dispatch
  `cls` also inlined, ~19% faster).
  Also landed: A64 multi-AP startup (PSCI CPU_ON via HVC from EL1, park
  trampoline, count/bitmap ports 0x4E0F/0x4E0E; `a64_smp_gate` at
  -smp 1/2/4), the A64 NANMAN1 boot manifest (SHA-256 verified in the
  core before the guest copy, `!MAN` on mismatch; `a64_manifest_gate`,
  wired into `uni_image_gate` and `a64_blob.sh`), an x86 BIOS mode
  selector (`src/boot/x86_selector.S`, CPUID LM probe chain-loads the
  x64 or i386 stub; `x86_selector_gate` on qemu64/qemu32/i386 — universal
  image layout integration still pending), and the RV64 bring-up core
  (`src/native/kan16_rv.S` passing `a64_test` on `-M virt` RV64;
  `rv64_core_gate`), and the UEFI loaders `BOOTX64.EFI`
  (`src/boot/bootx64.S`) / `BOOTAA64.EFI` (`src/boot/bootaa64.S`),
  which read ESP payload files via SimpleFileSystem
  (`NANUNI1.BIN`/`WINX64.BIN`/`GUEST.BIN` on x64,
  `CORE_A64.BIN`/`GUEST.BIN`/`NANMAN.BIN` on A64), exit boot
  services and hand off in long mode / at EL1 with the MMU off
  (the A64 loader also installs hang-loop exception vectors —
  the core sets no VBAR); gated by `tools/uefi_gate.sh` (x64
  reaches `GUI READY`; A64 boots the guest through the desktop
  init stages (the former post-`!S` halt was a guest label
  collision: kernel `CALL @np_init` bound to the compiler
  parser's `np_init`, leaving the nanproc table uncleared on
  `0xAF`-filled A64 RAM; labels renamed per file and the boot
  PID checks fixed); tampered guests print `!MAN` on both).
  The RV64 core (`src/native/kan16_rv.S`) now boots the product
  guest to `GUI READY` on `-kernel` and via its UEFI loader
  (`src/boot/bootrv.S`, hand-wrapped RISC-V PE, core linked at
  0x80100000, paging off after ExitBootServices; gated by
  `tools/uefi_gate.sh` RISC-V section), with the full FP family
  (bit-identical to A64 on `fmath_parity_test`), KABI ports/CAS,
  SVC/SVCRET/timer machinery, and NANMAN1 SHA-256 verification
  (`!MAN` on tamper, gated).
  The RV64 vector family is implemented too (bit-identical to
  A64 on `a64_vec_test`).
  AP guest execution is implemented on A64 as a one-shot slice: the
  BSP dispatches a self-contained task with the experimental OUTL
  0x4E10 port (descriptor {ap, pc, sp, status}); each AP interprets
  it with a private register file (0x42002000 + id*0x100), writes
  status 1 (or 0xFF if the task used SVC/SVCRET) to descriptor+3
  and parks.  AP mailboxes live at 0x42003000 + id*4 and control
  blocks at 0x42001000 + id*0x100; `tools/a64_ap_exec_gate.sh`
  verifies S at -smp 1 and O at -smp 2/4.  Remaining: the guest
  scheduler driving AP dispatch (one task per dispatch today).
- Header authentication: the 512-byte NANUNI1 header is mirrored into the
  unused last 512 bytes of each x86 window's 60,928-byte kernel region.  The
  manifest signs the whole kernel region, so both x86 manifests cover the
  header; the gate compares both embedded copies with the standalone header
  at LBA 9434.  A64 has its own NANMAN1 manifest (above).

## Migration order

1. Freeze the adapter table and guest/manifest offsets in a new
   `spec/UNIVERSAL_IMAGE.md` (this file).
2. Make `src/tools/uni_pack_prod.nas` a first-class stage in
   `build_arch.sh`; no guest changes.
3. Make each boot shim read the adapter LBAs instead of hard-coded windows.
4. Add the UEFI loaders (x86-64 first, then A64/RV64).
5. Sign the universal manifest once; keep per-arch development images.
6. Move all product acceptance to `uni_image_gate.sh`; require NANIX shell
   output once the guest boot reaches it.

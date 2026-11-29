# Source-level single-boot builder (S0-S5)

Status: the S0-S5 stage pipeline is implemented and gated by
`tools/source_pipeline_gate.sh` on a small guest.  S1 assembles 65,536 words
exactly from a pre-staged bundle, S2 packs the body byte-exactly, S3 signs and
verifies the manifest, S4 passes the direct full-image R2 gate, and S5 boots
with the expected serial.  The remaining work is the single-boot multi-tool
supervisor that runs the stages without host cooperation between boots.

Scope decision: S0 input may be a pre-staged source bundle/NFS image.  S1-S5
must execute in native blocks with no host text formatting, packing, signing,
or copying between stages.

## Existing pieces

- S1-like guest emit: `tools/nhost_cache_run.sh` translates nhost once into
  x86-64 blocks; self-host is exact in 4 s and the full 530,842-word guest is
  exact in 276 s.
- S2: `src/tools/nanpack.nas` reads GOLD/guest text from the primary master
  and writes the boot+kernel+guest body to the primary slave.
- S3: `src/tools/nansign.nas` reads the slave body, signs the manifest with
  the fw_cfg seed, and writes manifest/anchor back to the slave.
- S4: `src/lib/bootbuild.nas` + `tools/nanbuild_direct_gate.sh` copy a real
  4,313,088-byte product image (8,424 LMAX-derived sectors) from primary
  slave to primary master, read back every sector, and compare it exactly.
- S5: boot the resulting image.

The old GUI-key `build nan0s` path is not usable on the current product image:
the image stays in 720x400 text mode and never reaches the 1024x768 Terminal.
The direct builder engine is the R2 proof.

## Stage pipeline gate

`source_pipeline_gate` is the current S0-S5 proof.  It uses separate native
boots for nhost, nanpack and nansign and the direct builder gate for S4.  The
host only sequences the boots and moves disk fixtures; it does not assemble,
pack, sign, or format words.

## Missing supervisor

A single multiboot/cache supervisor should:

1. Preload nhost, nanpack and nansign guest word images and their translated
   blocks/masks at distinct RAM bases (QEMU loaders may place them; no host
   transformation).
2. For each tool: copy its guest image to the fixed G window, clear R/FLAGM/
   XPC/HALT/TRAP, set the word mask, and call the translated slot loop until
   HALT/TRAP.
3. Redirect nhost PUTC to a memory sink (or read its W_OUT words) and format
   the exact `NNNN_PPPPPPPP_FFFF` text itself.  Write the guest text and the
   nanpack header to the primary master.
4. Run nanpack from the master, then nansign on the same slave, then
   bootbuild write/verify.
5. Flush and reboot the produced image for S5.

No host `awk`, `cat`, `dd`, `truncate`, `xxd` or C VM may appear between
S1 and S5.  The input disk fixture is allowed by the S0 scope.

## Address plan

- Guest G window: `0x200000`.
- Tool cache bases: `0x2000000`, `0x3000000`, `0x4000000` (512-byte slots,
  mask tables immediately above each code blob).
- nhost W_OUT/V_IDX: existing `0x17C000` / word 6273.
- Direct builder sector buffers: `0x100000` word address, above the image.
- The supervisor itself stays below `0x2000000` and uses the cache ABI
  (`R=0x8000`, `FLAGM=0x8040`, `MASK=0x80C0`, `XPC=0x80D4`,
  `HALT=0x80D8`, `TRAP=0x80DC`).

## Gates

- `nhost_cache_gate`: self-host and full guest exact.
- `nanpack_gate` / `nansign_gate`: byte-exact body and signature.
- `nanbuild_direct_gate`: full-image R2 copy/readback/compare.
- New `source_singleboot_gate`: one QEMU boot, pre-staged bundle, S1-S5 native,
  then compare the produced image with the independently built reference.

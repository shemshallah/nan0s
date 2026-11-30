# Source-level single-boot builder (S0-S5)

Status: the single-boot source supervisor is implemented and gated by
`tools/source_singleboot_gate.sh` on a small guest.  One native x86-64 boot
runs nhost (S1, 65,536 words exactly), nanpack (S2, body byte-exact), and
nansign (S3, signed manifest), then checks the signed manifest magic (S4).
The produced image is byte-identical to an independent mkimg/nansign
reference, and S5 boots it to `H` + `!A`.  The full 4,313,088-byte product
image still uses the separate direct-builder R2 gate.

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

## Single-boot supervisor

`src/tests/native64/builder.c` compiled with `-DSUPERVISOR` is the supervisor.
`src/native64/builder_body.S` is a 32-bit multiboot wrapper that enters long
mode and calls the C blob at `0x300000`; `call_block` at `0x50000` saves the
callee-saved registers that translated blocks are allowed to clobber.  The C
supervisor installs OUTL/INL service stubs at `0x18000`/`0x18100`, including a
native SHA-256 service on ports `0x4E16`-`0x4E1A`.

`tools/source_sup_build.sh` links the supervisor with per-tool cache, mask,
guest and count constants.  `tools/source_singleboot_gate.sh` preloads:

- nhost cache `0x2000000`, masks at the cache end, guest at `0x10000000`;
- nanpack cache `0x8000000`, masks at `0x804C200`, guest at `0x10010000`;
- nansign cache `0x9000000`, masks at `0x907DC00`, guest at `0x10020000`;
- the supervisor at `0x100000` and its C blob at `0x300000`.

For each tool the supervisor copies the guest to `G=0x200000`, clears
`R/FLAGM/XPC/HALT/TRAP`, sets `MASKM` (`0x1FFFFF` for nhost, `0x1FFFFFF` for
the packer/signer) and dispatches 512-byte slots until HALT.  nhost's output
geometry is `W_OUT=0x17C000` and `V_IDX=6273`; the supervisor reads the word
stream directly and formats `NNNN_PPPPPPPP_FFFF` lines with near at word+6,
payload at word+2 and far at word+0.  It writes those lines and the
`NPK1 <gold_lba> <gold_len> <guest_lba> <guest_len>` header to the primary
master with its own ATA PIO writer, then runs nanpack and nansign from their
preloaded caches.  No host `awk`, `cat`, `dd`, `truncate`, `xxd`, packer,
signer or C VM runs between S1 and S4.

## Stage pipeline gate

`source_pipeline_gate` is retained as a stage-by-stage reference: it uses
separate native boots for nhost, nanpack and nansign and the direct builder
gate for S4.  `source_singleboot_gate` is the single-boot proof; the host only
prepares the S0 fixtures and the independent reference.

## Address plan

- Guest G window: `0x200000`.
- Supervisor wrapper: `0x100000`; C blob: `0x300000`; `call_block` and the
  port/SHA stubs live below `0x200000`.
- nhost cache: `0x2000000`, masks at `0x2236800`, guest `0x10000000`.
- nanpack cache: `0x8000000`, masks at `0x804C200`, guest `0x10010000`.
- nansign cache: `0x9000000`, masks at `0x907DC00`, guest `0x10020000`.
- Shared SHA gather scratch: `0x2000000` (used only once nhost has finished).
- nhost W_OUT/V_IDX: `0x17C000` / word 6273.
- Direct builder sector buffers: `0x100000` word address, above the image.
- The cache ABI is `R=0x8000`, `FLAGM=0x8040`, `MASK=0x80C0`, `XPC=0x80D4`,
  `HALT=0x80D8`, `TRAP=0x80DC`.  The supervisor itself uses the same ABI.

## Gates

- `nhost_cache_gate`: self-host and full guest exact.
- `nanpack_gate` / `nansign_gate`: byte-exact body and signature.
- `nanbuild_direct_gate`: full-image R2 copy/readback/compare.
- `source_singleboot_gate`: one QEMU boot, pre-staged bundle, S1-S4 native,
  compare the produced image with the independent mkimg/nansign reference,
  then S5 boots it.  PASS in 109 s on the 65,536-word guest: S1 nhost is
  exact, S2/S3 run in the same boot, the 590,336-byte signed image is
  byte-identical, and S5 prints `H` + `!A`.

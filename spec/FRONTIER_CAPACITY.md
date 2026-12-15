# NAN0S frontier capacity contract

One capacity target for every native image, so i386, x86_64, A64 and
(eventually) RV64 are interchangeable at frontier scale.  The most advanced
image is **GOLD**; every other image must meet or exceed gold's numbers with
the same guest-visible semantics.  Only the native core and boot shim may
differ per architecture; the guest code stream, the image contract (manifest
LBA 120, anchor 128, guest 129, 16 MiB NPAF window) and the table below are
shared.

## Target (single-node bare-metal AI/OS machine)

| capability | frontier target | notes |
|---|---|---|
| logical CPUs | **4096** | x2APIC 32-bit APIC ids (x86), PSCI MPIDR (A64), SBI HSM (RV64); 4096 per-core state pages |
| boot cores per gate | 4 / 64 / 256 | emulated ceiling today (QEMU); 4096 histogram gate in `rawsmp` |
| physical RAM | **1 TiB** on every image | i386 reaches it with 32-bit code segments in long mode (64-bit page tables), or PAE36 + ADDRX banked windows |
| guest word space | 2^37 words = 1 TiB on every image | |
| guest address space | 2^64 (ADDRH banks + ADDRX high-half windows, 256 TiB per window) on every image | 32-bit code addresses words; 64-bit addressing comes from ADDRH/ADDRX + the (lo,hi) ABI |
| ADDRH banks | 4 x 64 MiB low banks + ADDRX high windows | identical guest semantics on every image, i386 included |
| storage volume | **16 TiB** NPAF, LBA48, 512-byte sectors | |
| storage queue depth | **4096** commands, 64 tags/core | |
| VRAM | **16 GiB**, 256 queues, 8K scanout | |
| display | 7680x4320x32 | ramfb/virtio-gpu/VBE per arch, same FBINFO model |
| processes | **65536** | 96-word `nanproc` entries |
| threads per process | **4096** | `nanthr` slot arena |
| open files per process | 1024 | `nfd` table |
| tensor/KV arena | 256 GiB pinned per process, 1 TiB shared | |
| network | 64 virtio-net queues, 100 GbE class | |
| timers | instruction-count IRQ | deterministic, no wall clock in the core |
| model baseline | SmolLM2-135M Q4_0 resident | production vertical; regression is a stop-ship |

## Rules

1. **GOLD** is the image farthest along.  Today that is x86_64.  When gold
   grows a capability, every other image inherits it at equal or greater
   capacity.  There are no capacity exceptions: an image whose native code is
   32-bit must still expose the 1 TiB / 2^64 capacity, using long-mode
   compatible paging and ADDRH/ADDRX windows.
2. **Functional parity** means: same guest code stream, same image contract,
   same syscall/port/op semantics, same capacity-table entry, same gate.
3. No image may claim a capability without a gate that exercises it at the
   frontier number where the emulator allows, and at the largest supported
   number otherwise (256 vCPUs on QEMU vs 4096 declared).
4. Each kernel publishes its capacity table in a fixed guest word block so a
   gate can read it from any image and compare architectures.

## Gates to create

- `frontier_capacity_gate` - read the published table per image, require
  equality with this contract (or the documented ceiling).
- `frontier_cpu_gate` - 4096-core histogram (`rawsmp`), 4/64/256 real boots.
- `frontier_mem_gate` - 1 TiB word arithmetic and ADDRH/ADDRX windows; i386 PAE 4 GiB.
- `frontier_store_gate` - 16 TiB LBA arithmetic, 4096-deep queue drain.
- `frontier_gpu_gate` - 16 GiB VRAM descriptor walk, 8K mode.
- `frontier_proc_gate` - 65536 processes, 4096 threads, 1024 fds.
- `frontier_model_gate` - SmolLM2-135M Q4_0 vertical on every image.

## Status (2026-12-10)

| image | state |
|---|---|
| x86_64 | **gold**. ADDRH 4 banks + ADDRX >4 GiB + LA57 bank; nansmp/AP startup; 64-bit tensors; `N64 OK`. |
| i386 | same guest stream (parity gate green: 585562 words, policy 0x2/0x3 only); nansmp + AP startup exist; the core is now source-derived (`src/native/kan16.xa`, `source_gold_gate` reproduces 512+15202 bytes byte-for-byte) with a branchless predicate path and FLIP/LSTEP; ADDRH still traps `!A` and the 1 TiB / 2^64 path is not implemented yet. |
| A64 | optab/ports/ADDRH/timer/virtio storage gated; display write, multicore and product boot open. |
| RV64 | no core or shim; may not claim any capacity. |

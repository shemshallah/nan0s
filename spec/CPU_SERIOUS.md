# CPU-serious plan: native x86 shim, NaN-native everything else

Status: active. This document is the contract for speed work. It does not
replace `spec/NANVM_SPEC.md`; it fixes *where* each layer lives and which
gates must stay exact. The sizing/throughput arithmetic is in
`spec/FRONTIER_PERF.md`.

## 1. The split

The product target is bare x86 (BIOS -> protected mode -> NaN16), not v86.
v86/qemu are test harnesses only.

### Must be native x86 (the S1 shim)

These are dictated by the CPU, firmware or the act of fetching a NaN word:

1. Vendor ROM and reset vector.
2. Stage 1 boot sector (raw x86).
3. Real-mode BIOS calls: E820, VBE, INT 13h disk reads.
4. GDT/CR0 setup, protected-mode far jump, A20.
5. IDT entry stubs. A stub may do nothing but forward to a NaN handler.
6. Raw port I/O (`in`/`out`), CPUID, RDTSC, MSR access, MMIO.
7. The NaN16 execution core (fetch/decode/predicate/dispatch). Something
   native must turn NaN words into host actions until NaN16 silicon exists.
8. The boot-time guest loader (ATA read into guest RAM).

Everything in this list is kept small, audited and replaceable per host
(x86, AArch64, RISC-V). No filesystem, allocator, GUI, network protocol or
application logic may land here.

### Must be NaN-native

These have no hardware excuse to be x86:

- PIT/tick accounting and the scheduler policy.
- Keyboard scancode decode, keymap, modifiers, repeat.
- ATA command sequences and IDENTIFY parsing (`src/lib/ata.nas`).
- PCI enumeration and device policy.
- Allocator (`src/prog/nalloc.nas`), arenas, alignment.
- NaNFS / NFS2 filesystem and block allocation.
- Cartridge loader/ABI, TOC, seals.
- NIC logic and the whole NaNNet stack.
- Graphics: framebuffer drawing, NaNGlyph, windows, scaling.
- Apps: Terminal, Monitor, Hex, Settings, NaNNet, utilities.
- Tooling: `nasm0` and the NaN-native translator back ends.

The native core exposes only primitives. A NaN driver reaches hardware with
`INB/INW/OUTB/OUTW/OUTL/OUTSW`, `CPUID`, `RDTSC`, `KEY/KEYQ`, `TICK`,
`VPOKE/VPEEK`, `DISPSET/FBINFO/VSYNC/FBCOPY/FBFILL`. A driver never needs a
new x86 line unless a new *primitive* is missing.

## 2. Performance law

1. **No host C/Python/JS in the execution path.** A native-core JIT or
   translator may emit machine code, but the decision logic and program
   transformation must be NaN where it is not hardware-bound.
2. **Semantics first.** A new op lands in `spec/NANVM_SPEC.md` and
   `aarch64/android/core/OPS.md` before it lands in a core. The C core remains
   a conformance harness, not the definition.
3. **Bit-exactness gates are non-negotiable.** `ncc_libm_exact`,
   `ncc_donut_exact`, M1-M62, `ncc_ctests`, `ncc_torture` and `qgate` define
   "still correct".
4. **Guest code is demand-mapped in the C harness and flat in bare metal.**
   A 100 MB+ C heap and a 1 GiB payload ceiling are already supported.
5. **Decode once.** The native core may cache decoded blocks keyed by PC and
   invalidate only when a guest writes a translated code page.
6. **NaN-native libraries beat generic interpreted C.** Matrix, attention,
   tokenizer and sampling loops get NaN-native kernels; the C compiler calls
   them through documented builtins or the ABI.

## 3. Work items

### 3.1 Native core (allowed to be x86)

The x86-64 bring-up lives in `src/native64/`: a 32-bit boot-sector entry builds
identity page tables for the first 1 GiB, enables PAE/LME/paging, loads a 64-bit
GDT and prints a COM1 banner from 64-bit code (`tools/qgate64.sh`).  The x86-64
host execution core (`src/native/kan16_x64.xa` / `nan16_x64.nan`) now boots the
same 530,842-word product guest and reaches `NANIX SHELL READY`; the 32-bit and
64-bit host cores are byte-parity on the ISA guest and the product guest
(`tools/core32_64_parity_gate.sh`).  The product now exercises the 64-bit
`(lo,hi)` APIs (`narena64`/`nten`/`nmat`); `ADDRH` high-half execution is the
remaining guest-ABI step.

The boot loader reserves a **128-sector (64 KiB) kernel window**; the guest
image starts at LBA 129 and is staged at 0x20000.  The kernel can grow to
64 KiB without moving the guest ABI again.

- [x] x86-64 host core product boot: same guest, same ISA output, same
      `NANIX SHELL READY`; `core32_64_parity_gate` PASS.  ATA loader now matches
      the 32-bit gold (`G=0x200000`, `0x80` dwords/sector, no second pass).
- [x] 64-bit `(lo,hi)` product ABI: `gui_sched_boot.nas` includes
      `n64`/`narena64`/`nten`/`nmat`; `n64_probe` allocates from a 64-bit
      arena, builds an `nten` descriptor, checks a 64-bit tensor pointer and
      runs an `nmat` DP4B dot.  `native_product_n64_gate` PASS prints
      `N64 OK`.  The S1 x86_64 KABI interpreter now implements DP4B (0x4A),
      so `n64_probe` no longer faults before the GUI scheduler starts;
      `nan0s_gui64_gate` and `nan0s_gui64_sched_gate` PASS.  `ADDRH`/high-half
      execution remains native-core-only.
- [x] Native x86-64 GUI: `nan16_x64.nan` + `gui_sched_boot.nas` reaches the
      1024x768 desktop + Terminal; `nan0s_gui64_native_gate` PASS in 70 s
      including two boots (2,359,296 framebuffer bytes, 595,584 Terminal
      bytes each).  Measured startup: 13.3 s first boot (format + seed +
      save), 5.5 s reboot from the NPAF disk snapshot.  Fixed: nasm1 label
      table capacity (511 -> 8191; the x64 body has ~598 definitions), VBE
      linear-framebuffer BAR mapping, initial process FLAGM=1, and bounded
      ATA BSY/DRQ waits that fail cleanly instead of stalling.  The snapshot
      lives at LBA 16384, past the 1.44 MiB boot window; first boot seeds
      and saves (`S`), later boots load it (`P`).
- [x] `ADDRH` high-half bank (native): port 0x4E15 sets/reads a per-context
      ADDRH; ADDRH=1 selects a 64 MiB bank at physical 0x18000000, ADDRH=0 the
      low G, and other values trap `!A`.  The product n64 probe allocates and
      dots a tensor in the high bank (`N64 OK`) on both native cores.
- [ ] Full 64-bit guest address space: grow the high bank beyond 64 MiB and
      realize the C oracle's ADDRH/high-half behavior.
- [x] Native nansmp control ports: CPU id, steps, IPI, CAS, fetch-add and
      fence are implemented in both native cores (`0x4E08..0x4E0D`).  The
      nansmp CAS/fetch-add read the NaN payload at **word+2**; both cores pass
      the native CAS/fetch-add/CPU-id transcript (`nansmp_native_gate`).
      CAS is real `LOCK CMPXCHG` and fetch-add is `LOCK XADD`.
- [x] x64 dispatch preserves the `BOOL` predicate: the 64-bit near-jump
      trampoline used `EDI` for the table target and clobbered the predicate
      `nib` leaves there.  `BOOLP` now saves it across dispatch; `BOOL.8` is
      exact and `nansched_native_gate` covers it.
- [x] Native AP startup (32-bit core): the BSP enumerates logical CPUs with
      CPUID.1, copies a 16-bit trampoline to 0x6000, sends INIT-SIPI-SIPI
      through the xAPIC, and APs enter flat protected mode at 0x6200.  Each AP
      records its LAPIC id in the SM_FLAGS table and increments SM_DONE with
      `LOCK INC`; the BSP packs the ids into a 32-bit bitmap exposed on port
      0x4E0E (0x4E0F is the logical CPU count).  `native_ap_gate` PASS for
      i386 -smp 1/2/4 (`S1A0`, `S2A2`, `S4AE`).  The x64 host core remains
      BSP-only (its APs would need a long-mode trampoline).
- [x] Native AP product binding on CPU 0: `gui_sched_boot.nas` reads the CPU
      count and AP bitmap, initialises the F2 scheduler with the real nansmp
      ops, binds `nansched_nansmp`, and runs one add/push/pop.  The product
      prints `SMP <ncpu> AP <bitmap>` on multicore boots;
      `native_product_smp_gate` PASS for 1/2/4 CPUs.  The nansmp ports
      (0x4E08..0x4E0F) bypass the KABI KENTRY/KIN gate; without that they
      collide with a product that has a real kernel entry.
- [x] Native multi-AP guest work (32-bit): every AP maps virtual 0x8000 to a
      private 4 KiB interpreter state page and runs the guest concurrently.
      The AP copies the BSP machine constants, overrides R/STEPS/FLAGM/KABI,
      and enters the same interpreter loop; G stays shared.  The gate runs
      1000 atomic fetch-adds per AP and APIC id 1 reports the total:
      `AP 000003E8` on 2 CPUs, `AP 00000BB8` on 4; `native_ap_guest_gate`
      PASS.  The x64 long-mode AP trampoline remains.
- [x] x64 long-mode AP startup: 16-bit trampoline -> PAE/LME -> 64-bit AP
      worker, with the xAPIC window mapped by a 2 MiB page.  APs report their
      CPUID initial APIC ids and park; `native_ap_gate` PASS on x64 1/2/4.
- [x] x64 AP guest contexts: each AP builds per-AP 4-level page tables,
      aliases virtual 0x8000 to a private interpreter state page, and runs the
      same guest program.  `native_ap_guest_gate` PASS on i386 and x64
      `-smp 1/2/4` (AP totals 0 / 1000 / 3000).
- [x] Runtime word count and mask (`mem_size`, CPUID `0x4E4D00FF`).
- [x] Dynamic C address space and 100 MB heap.
- [ ] Decoded block cache: decode once, validate once, execute tokens.
- [ ] Superinstruction fusion in the decoded stream: common
      `LD/ST/LDB/STB` + `ADD/SUB/CMP/JMP` pairs, FMA-shaped float pairs.
- [x] Native vector handlers for the full 0x50-0x5F family. VDP4B and the
      packed VADD8/VSUB8/VADD32/VSUB32/VMUL32 paths use SSE2 (four 128-bit
      chunks). VLOAD/VSTORE gather/scatter four dwords per SSE2 step on
      aligned, normal-G ranges; unaligned, RAW-window and wrapping ranges
      fall back to the exact byte loop. The scalar handlers remain as the
      fallback tier.
- [x] CPUID/XSAVE feature steer: XSAVE+AVX+AVX2 detection, CR4.OSXSAVE,
      XCR0=7, feature bit 8 in the machine query, `vzeroupper` on exit.
- [x] AVX2 tier for VDP4B and VADD8/VSUB8/VADD32/VSUB32/VMUL32 (two
      256-bit chunks per 512-bit register), selected at runtime; SSE2
      remains the fallback.
- [ ] AVX-512/NEON/RVV lowerings.
- [ ] Native block chaining for loop back-edges; step budget exact.
- [x] Baseline NaN->x86 translator for basic blocks: NaN-native encoders
      in `src/translate/x86.nas`, driver in `src/translate/block.nas`,
      native `CODELEN`/`EXECN` shim. Covers MOVI/MOVHI/ADD/SUB/ADDI/SHL/
      SHR/SAR/CMP/CMPS/LD/ST/LDB/STB and JMP/JMPR/RET block terminators.
      Guest flags live in `FLAGM`; JMP[cond] tests the predicate mask and
      selects target/fallthrough with cmov. Gate `tools/xlate_x86.sh`
      runs ALU, memory, unsigned and signed branch blocks exactly.
- [ ] AArch64 backend for the same translator IR.
- [ ] RISC-V backend for the same translator IR.
- [ ] CPU/feature steer: CPUID-driven choice of scalar, SSE2, AVX2, NEON,
      RVV; one semantic path.

The translator itself is NaN. The native core only provides the final
"execute these bytes" primitive and the port shim. This is the line that keeps
the JIT from becoming a second hidden operating system.

### 3.2 New SIMD/AI primitives (native core, specified first)

- [x] `DP4B d,a,b`: four signed i8 lanes in each payload, dot product to
      int32, exact integer, Z/L flags.
- [x] 512-bit abstract vector family (0x50-0x5F): 16 vector registers,
      VZERO/VBCAST/VLOAD/VSTORE, packed-i8/i32 add/sub/mul, VDP4B (16 lanes,
      64 MACs), VGET/VSET. C reference exact; the full family is exact on
      bare x86, with VDP4B lowered to SSE2. Wider SIMD is the next step.
- [x] `VDP4B4 d,a,b` (0x4C): Q4 weights x Q8 activations, 8 products per
      32-bit lane = 128 MACs/instruction, exact int32, `b+1` wraps.  Native
      scalar exact; C reference exact.  Gates: `nan_q4`, `nan_q4lm`.
- [ ] SIMD (SSE2/AVX2) lowering for VDP4B4; scalar is correct but slow.
- [ ] `FMA d,a,b`: fused f32 `d = a*b + d`, one rounding, explicitly gated
      against the libm/donut vectors.
- [ ] `DP2H d,a,b`: two f16 lanes, dot to f32 (after DP4B is proven).
- [ ] `CVTPK`: f32 <-> packed f16 lanes.

These are ISA primitives, not a matrix library. A matrix library built on
them stays NaN.

### 3.3 NaN-native runtime

- [x] `src/lib/narena.nas`: aligned bump arena, mark/release/reset, no
      freelist, for inference activations and KV blocks.
- [x] `src/lib/nmat.nas`: packed-i8 matmul built on `DP4B`, with tiling and
      a scalar reference in the same file.
- [x] Aligned C allocation (`aligned_alloc`) in ncc, backed
      by the S0 allocator.
- [x] `src/lib/narena64.nas`: 64-bit `(lo,hi)` arena, 64-bit mark/release,
      4 GiB-crossing pointer test.
- [x] `src/lib/nten.nas`: 64-bit tensor descriptors and path arithmetic with
      64-bit strides and a 4 GiB crossing.
- [x] `src/lib/nmat.nas` `nmat_dot64`: DP4B into a signed 64-bit accumulator,
      proven past 2^32 and on negative vectors.
- [x] `nmat_i8_64`: 64-bit tensor descriptors, strides and result words for
      the packed-i8 matmul.
- [x] NaN task scheduler: contexts, run queue, `nanthr` threads and the
      `nansched_mp` per-CPU policy are compiled into the product; the S1
      prototype binds them through `nansmp`.
- [x] Native nansmp binding on CPU 0: both native cores implement the control
      ports and pass the CAS/fetch-add/CPU-id transcript.  `nansched_mp` binds
      the production ops table through `nansched_nansmp` on the native cores.
- [x] Native AP startup on the 32-bit core: real INIT-SIPI-SIPI, APIC ids and
      `LOCK INC` handshake; `nansched_mp`/`nansmp` remain the guest-side
      multicore ABI.
- [x] Native AP product binding on CPU 0: the product scheduler policy is
      bound to the real nansmp ops and reports the AP bitmap.
- [ ] Native AP guest work: schedule contexts on APs and add the x64
      long-mode trampoline.
- [ ] Huge-page hint and zero-copy model load (`mmap` equivalent) once a
      storage-backed model loader exists.

### 3.4 Proof/bench gates

- `tools/nan_simd.sh`: DP4B vectors, exact output on C and native x86. Done.
- `tools/nan_vec.sh`: full 512-bit vector family, C reference + native x86. Done.
- `tools/nan_vec_native.sh`: native VZERO/VBCAST/VDP4B/VGET/VSET. Done.
- `tools/nan_vec_avx2.sh`: proves the AVX2 tier is active and exact under
  qemu `-cpu max`. Done.
- `tools/nan_bench.sh`: VDP4B vs DP4B packed-i8 throughput, exact
  checksums on both cores. Done.
- `tools/nan_q4.sh`: VDP4B4 Q4xQ8 lanes, exact on both cores. Done.
- `tools/nan_q4lm.sh`: 64-wide Q4 GEMV language-model token loop, exact
  on both cores. Done.
- `tools/ncc_dp4b.sh`: C `dp4b(a,b)` builtin emits 0x4A. Done.
- `tools/nmatmul.sh`: 8x8x8 packed-i8 matmul on DP4B, both cores. Done.
- `tools/narena.sh`: alignment, overlap, mark/release, reset, exhaustion. Done.
- `tools/narena64.sh`: 64-bit arena, high-half base, 4 GiB crossing. Done.
- `tools/nmat64.sh`: DP4B into a 64-bit accumulator past 2^32. Done.
- `tools/cpu_serious_gate.sh`: runs the whole CPU-serious set in one place:
  `core32_64_parity_gate`, `narena64`, `nten`, `nmat64`, `nmat64x64`,
  `nancore_scale`, `ncscale`, `nansmp` (2/4 CPUs), and `nanthr` (oracle;
  S1 acceptance optional).  PASS; the legacy 64-bit native images are now
  manifest-signed instead of stopping at `!MAN`.
- `tools/nmat64x64.sh`: 64-bit-descriptor matmul, both cores. Done.
- `tools/nten.sh`: 64-bit tensor paths, 64-bit strides, 4 GiB crossing. Done.
- `tools/nten.sh`: 64-bit tensor paths, 64-bit strides, 4 GiB crossing. Done.
- `tools/ncc_aligned.sh`: `aligned_alloc` 16/32/64, writes, free, realloc. Done.
- `tools/cpu_bench.sh`: one NaN program, measured on the C core and the
  native x86 core; prints guest steps and wall time. Thresholds are recorded,
  not guessed. Next.
- Existing bit-exact gates must stay green after every step.

## 4. Why this order

The native core is the only layer that can make *all* guest code faster, so
decode caching and SIMD primitives come first. The NaN libraries then make the
AI-shaped work fast without moving policy into x86. The translator is last in
this phase because a bad translator is worse than a good interpreter; it is
built behind the same exact gates.

## 5. 64-bit sizing law

Frontier inference makes 32-bit sizes a dead end: 7B Q4 weights are about
3.5 GB, 70B Q4 about 35 GB, and KV caches are larger than the weights at long
context. The VM word count may be 2^31+ and a tensor offset can cross 4 GiB.

Rules for every new library/API:

1. A pointer or size is a `(lo,hi)` pair of 32-bit words, low first. Never add
   a new API that takes a bare 32-bit pointer/size as its only form.
2. Dimensions that are structurally small (heads, tiles, kernel K) may be
   32-bit, but **strides, offsets, byte counts and accumulator totals are
   64-bit**.
3. Alignment is in words; 16 words = 64 bytes is the SIMD tile alignment.
4. DP4B returns int32, but reductions accumulate in signed 64-bit. `nmat_dot64`
   is the reference; a 32-bit fast path is allowed only when K is bounded and
   the bound is checked.
5. The C ABI is still 32-bit pointers. That is a declared transition limit,
   not a design choice: `ADDRH`/64-bit indices (NaNVM1 §4.1) must land before
   a C object can exceed the 1 GiB payload window. No new NaN library may
   assume it will stay 32-bit.
6. Weight/KV/activation buffers are 64-byte aligned and tiled. The tile
   descriptors use 64-bit strides.

Sizing sanity (single token, Q4, 4-bit weights, 8-bit activations):

| model | weights | MACs/token | 32-bit-only? |
| --- | --- | --- | --- |
| 1B | ~0.6 GB | ~1e9 | no |
| 7B | ~3.5 GB | ~7e9 | no |
| 70B | ~35 GB | ~7e10 | no |
| 405B | ~200 GB | ~4e11 | no |

DP4B is one four-lane primitive. It is not sufficient by itself for frontier
throughput; the next ISA step is a packed-dot form that consumes more than one
32-bit payload per operand (or a vector register file), and the native core
must execute it as one host SIMD sequence. The 64-bit descriptors and 64-bit
accumulators above are sized for that step now.

## 6. Non-goals for this phase

- No Python/JS in the runtime.
- No second VM document.
- No GPU claim; the first target is useful CPU tokens/s on one core, then
  multi-core, then optional GPU.
- No "trust the optimizer" shortcut around the exact-math gates.

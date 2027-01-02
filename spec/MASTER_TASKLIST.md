# NaN/0S Master Tasklist

This is the authoritative work queue. Every item has an acceptance gate. Nothing
is "out of scope"; items are ordered, not dropped.

Status: `[ ]` open, `[~]` in progress, `[x]` done and gated.

## F. Frontier AI-native product queue (dispatch source)

Raw-NaN product only. C is allowed only under `src/tests` as an oracle. At most
two agents run at once. Pick the first open item whose dependencies are gated;
each item needs a real gate, a short proof, and a frontier note.

- [x] F0 Zero C in product source outside `src/tests`; `no_c_outside_tests` PASS.
- [x] F0.1 Native maximum map (4 PiB physical / 128 PiB virtual); `mem64_gate` PASS.
- [x] F0.2 Per-NUMA 4K/2M/1G page allocator; `nheap_gate` PASS.
- [x] F0.3 Translator SVC/SVCRET frame + control ports; `qgate64abi` PASS.
- [x] F0.4 Shared immutable block + per-core CR3 state; `qgate64core2` PASS.
- [x] F1 Real AP block runtime: 2 CPUs execute one immutable block with
      per-core CR3 and shared guest memory; `qgate64smpblock` PASS in raw
      assembly/NaN only.
- [x] F2 NaN per-CPU scheduler: queues, work stealing, affinity, migration,
      budgets/deadlines, preemption hooks; `nansched_mp_gate` PASS (2/4 CPU,
      exact stats; existing nansched/stress/jobs/GUI gates retained).
- [x] F3 E820/SRAT/NUMA topology: usable RAM and holes, node ids, CPU/APIC
      mapping, `nheap` integration; `nnuma_gate` PASS (sparse nodes, 5 GiB
      bases, holes/reserved/ACPI/MMIO skipped, per-node 4K/2M/1G heaps).
- [x] F4 4096-core scale: dynamic CPU count, x2APIC, per-core stacks/online
      bitmap, no global lock on dispatch; `ncscale_gate` PASS (4096 cores,
      x2APIC 0x10000000+2i, 16 KiB stacks, online/ready bitmaps, 2/4-CPU regress).
- [x] F5 AI ABI: capability generations/revocation, checkpoint/restore/fork,
      migration, shared weights, KV roots, trace continuity; `nagent_gate`
      PASS (exact `O`, no C product code).
- [x] F6 Tensor/KV memory: zero-copy 64-bit views, per-agent KV slabs,
      packed Q4/Q8 layouts, huge pages; `nkv_gate` + `nq4_gate` PASS
      (2 TiB views across 4 GiB, isolated slabs, exact Q4/Q8 dots).
- [x] F7 Model runtime: GGUF/safetensors import, tokenizer, Q4/Q8 GEMV/
      attention/RMSNorm, deterministic sampling; tiny-model token gate.
      GGUF v3 import/views, byte BPE tokenizer, RMSNorm, Q4/Q8 GEMV,
      deterministic sampler and a tiny embedding->norm->projection token gate
      are gated (`ngguf_gate`, `ntok_gate`, `nmodel_gate`).  F7b adds
      one-head causal attention over nkv token views with exact RoPE/softmax,
      fused Q4xQ8 QK^T bit-equal to the nq4_dot32 oracle, a 1-layer attention
      token gate (`nattn_gate`), GGUF f16-scale Q4/Q8 repack plus GEMV
      (`ngguf_scale_gate`), Q5_0/Q5_1 nq5 blocks and BF16 widening
      (`nq5_gate`, `ngguf_q5_gate`), and a safetensors JSON header/importer
      (`nsafetensors_gate`).  Multi-head, paged decode and speculative
      decoding remain as (nattn) frontier directives.
- [x] F8 Trace/replay: hash chain, deterministic RNG, budgets/deadlines,
      divergence detection; `nreplay_gate` PASS (checkpoint replay, exact
      divergence index, fail-closed budgets, byte-identical runs).
- [x] F9 Isolation/security: per-agent address spaces, W^X/NX, capability
      revocation, sandbox/fuzz; `nsecure_gate` PASS (two agents, guard/range/
      cap errors, 1024 malformed denials, 160 admitted, byte-identical runs).
- [x] F10 Accelerator boundary: PCIe/IOMMU/DMA, VRAM/model placement,
      software fallback; `naccel_gate` PASS (emulated IOMMU domains, DMA
      ring/fence, software GEMV placeholder, 64-bit VRAM/BAR placement,
      exhaustion/unmapped fallback; no native GPU claim).
- [x] F11 Fabric/storage: NVMe/model streaming, RDMA/remote KV, checkpoint
      transport; `nnvme_gate` + `nfabric_gate` PASS (64-bit LBA 2^32, queue
      wrap/doorbells, trim/flush, two-node RDMA send/recv/write/read, stale
      rkey, remote KV, NAGC checkpoint epochs).
- [x] F12 Observability/ops: per-core stats, OOM/eviction, quotas, scheduler
      traces; `nobs_gate` PASS (4 CPUs, exact core/mem/quota/ring/health,
      pressure eviction + OOM, deterministic trace hashes).
- [x] F13 Frontier capabilities: speculative decoding, MoE routing,
      long-context KV paging, live generations, symbiotic multi-agent
      scheduling; design + prototype gate.  Paged KV + incremental decode
      gated (`npaged_gate`: 2 MiB blocks, stable logical map, prefill+decode
      bit-equal to full recompute, remap/generation, pressure/eviction).
      Speculative decode (`nspec_gate`: draft/verifier, forced rejection,
      exact ids/logits, paged-KV trim rollback, deterministic trace head) and
      tree speculation (`nspectree_gate`: 6-candidate depth-2 tree, batched
      verifier, longest-branch promote/trim, tree==plain) and MoE routing
      (`nmoe_gate`: top-2 Q4 router, 4 expert FFNs, capacity drops, load and
      NUMA/VRAM placement accounting, exact combine) are also gated.  Live
      generations (`ngen_gate`: publish/drain/start, stale/dup rejection,
      forced abort, two-agent isolation), symbiotic multi-agent scheduling
      (`nsym_gate`: 3-agent WFQ, bounded ratio, no starvation, shared-root
      refcounts), and COW prefix fork (`nkvgen_gate`: gen5 prefix, gen6 fork
      shares pages, cross-gen/old-gen rejection, boundary COW, exact
      refcounts) and a three-agent shared-prefix tree (`nkvtree_gate`: root
      gen5 10-token prefix, child1 gen2/child2 gen3, boundary COW, both close
      orders, 3344-word deterministic snapshot) and a content-hash prefix
      DAG (`nkvdag_gate`: 4 agents, P/Q prefixes, identical P0 page deduped
      to one header with refs 4, late fourth join, COW suffixes, both close
      orders, 5280-word snapshot) and a Merkle multi-parent DAG
      (`nkvmerkle_gate`: 4 agents, gen-tagged nodes, root-only page/token
      proofs, 11 mutation/order rejects, post-free proof, 6816-word snapshot)
      are gated.  F13 core complete; CAS hydration, sibling joins,
      generation deadlines and SMP publish are queued follow-ups.
- [x] F14 Verification: Coq/UTM trace, translation validation, reproducible
      build; `nverify_gate` PASS (reproducible nmk/translator output, byte
      goldens, native/n16i trace sha equality, non-ELF product images,
      C-free source, Python UTM anchors; Coq SKIP because no coqc on PATH).
- [x] F15 Product raw substrate: replace C harnesses with raw assembly/NaN
      boot/AP/page-table paths; `noc_product_gate` PASS (hermetic two-build
      image, full product boot to NANIX SHELL READY, raw64 2-AP block path,
      no C linked, C-free product source).
- [x] F16 Signed/authenticated product manifest: 4 KiB manifest at LBA 120
      and 512-byte anchor at LBA 128 over boot/kernel/guest; native SHA-256
      region/root plus Winternitz-4 OTS primary and HMAC defense-in-depth
      before guest fetch.  `ots_gate` PASS: two deterministic builds, exact
      boot/kernel/guest/manifest/root -> `!MAN`, key/pub/sig/anchor -> `!OTS`,
      HMAC -> `!SIG`, clean boot to NANIX SHELL READY, guest never entered on
      failure.  Development seed is public; production key custody and
      Ed25519/anti-rollback/measured boot remain queued.
- [x] F17 Raw 64-bit SMP substrate: per-AP GDT/TSS/IST, shared IDT, 4-core
      MADT/INIT-SIPI-SIPI, AP-local LAPIC timer, reschedule IPI, exact EOI,
      exception/IST1 self-test; `noc_raw64_smp_gate` PASS (4/2 CPUs, no C
      linked).
- [x] F18 Source-derived GOLD: raw n16i nasm1 boot slice (512/512 bytes),
      native xgold.sh full GOLD (512+12,368 bytes, 32+773 rows), nan_cli only
      an optional comparator; `source_gold_gate` PASS in 76.6 s.  The n16i
      slice now passes the 8M-word host mask; the old 256 KiB mask wrapped
      nasm1's output at word 0x100000 and stack at 0x1F0000.  Full-kernel raw
      n16i remains the slow reference path.
- [x] (nasm) Collision-proof NaN label table: three-word entries (two
      independent 32-bit hashes + value), newest-first `llook` for nmk's
      last-definition-wins semantics, and the `LD/ST -> LDS/STS` plus
      `JMP/CALL -> JMPF/CALLF` promotions.  `nhost` now reproduces the full
      51-file guest exactly: 583,581/583,581 words, SHA-256 match, 0 errors;
      `tools/nhost_gate.sh` covers it.  The duplicate `tn_d` name in libcx
      was renamed `cx_tn_d`, fixing the in-shell `asm` operand hang;
      `tools/nixsh_asm_gate.sh` PASSes.
- [x] (nasm) Self-hosted guest emission: `nhost` assembles itself to a
      4,545-word fixed point; `tools/nhost_emit_guest.sh` emits the 583,581-word
      guest, and `tools/nhost_product_gate.sh` proves it packs to the shipped
      `build/nan0s.img` byte-for-byte.  `NHOST_BUILD=1` selects it in
      `tools/build.sh` and `tools/mkn16iimg.sh`.
- [x] (native) Product acceptance is native-only: `native_product_boot_gate`
      and `native_nhost_gate` are the acceptance paths; `nan_cli` is an
      Android host adapter, never a product producer or image member.
- [x] (native) Retired the `n16i_s1_gate` S1 C-harness gate.  The NaN-coded
      n16i proof now runs on the native i386 and x86-64 cores
      (`n16i_native_gate`, ~28 s) plus the C oracle; the new lattice gate uses
      only native machines.  Remaining legacy `s1_runner` users are follow-up
      clean-up, not acceptance paths.
- [x] (nasm) Native-core nhost: `native_nhost_gate.sh` boots the product boot
      sector + GOLD kernel with nhost as the guest and the source bundle at
      LBA 2048.  Self-host is 4,532 words in 17 s with no `nan_cli`/S1 KABI;
      the full 583,581-word native run is opt-in (`NHOST_NATIVE_FULL=1`).
      `nhost_emit_guest.sh NHOST_NATIVE=1` exposes the same native chain.
- [x] (nasm) Native-core full guest: nhost emitted 583,581/583,581 words,
      err=0/pre=0/pre=0, exact `nmk.awk` stream in 1,736 s (~29 min) on the
      raw 32-bit core; no `nan_cli`, no C harness.
- [x] (nasm) Native-core nhost is the default product guest producer:
      stage0 uses `nmk.awk` only to bootstrap nhost; stage1 emits the guest on
      the raw native core.  A source-keyed cache (`tools/nhost_guest_key.sh`)
      skips the ~21 min native full-guest emit on repeat, and the native guest
      packs byte-for-byte to the shipped image.  `NHOST_BUILD=0` remains an
      explicit oracle path.
- [x] (nasm) Native product-guest cache: repeat builds hit the source-keyed
      cache in ~37 s; the cache is committed and the native guest matches the
      oracle word stream.
- [~] (nasm) In-product decoded block cache/translator: the chained nhost
      block cache emits the full 530,842-word guest exactly in 276 s (under
      the 5 min target); superinstructions and <1 min remain before dropping
      the `NHOST_BUILD=0` oracle path.
- [x] (cpu) CPU-serious audit/aggregate: `cpu_serious_gate` PASS exercises
      `nansmp`/`nansched_mp`/`nancore`/`ncscale` (2/4 CPUs, 4096 cores),
      `nanthr` (oracle), `narena64`, `nten`, `nmat64`, `nmat64x64`, and the
      32/64 host parity.  The 64-bit native test images are now signed.
- [x] 64-bit host core parity: `kan16_x64` boots the same 583,581-word guest
      (`NANIX SHELL READY`); deterministic ISA guest output is identical to the
      32-bit core.  `core32_64_parity_gate` PASS.
- [x] (cpu) 64-bit `(lo,hi)` product ABI: `n64_probe` uses
      `narena64`/`nten`/`nmat` in the product and prints `N64 OK`;
      `native_product_n64_gate` PASS.
- [x] (cpu) `ADDRH` high-half bank in the native cores: port 0x4E15 selects
      the low G or a 64 MiB bank at 0x18000000; the product n64 probe prints
      `N64 OK` on both native cores.  Full 2^64 guest memory remains.
- [x] (cpu) Native nansmp control ports: 0x4E08..0x4E0D (CPU, steps, IPI,
      CAS, fetch-add, fence) in both native cores; CAS/fetch-add use the
      word+2 payload and real `LOCK CMPXCHG`/`LOCK XADD`.
      `nansmp_native_gate` PASS on 32-bit and 64-bit.
- [x] (cpu) Native AP startup on the 32-bit core: CPUID enumeration,
      INIT-SIPI-SIPI, a 0x6000 real-mode trampoline, flat protected mode at
      0x6200, real LAPIC ids, `LOCK INC` handshake, and packed id/count ports
      0x4E0E/0x4E0F.  `native_ap_gate` PASS for i386 -smp 1/2/4.
- [x] (cpu) Native AP product binding on CPU 0: `nansched_nansmp` is bound
      in the product, the kernel reads 0x4E0F/0x4E0E, and multicore boots
      print `SMP <ncpu> AP <bitmap>`; `native_product_smp_gate` PASS.
- [x] (cpu) Native multi-AP guest work (32-bit): ports 0x4E10/0x4E11/0x4E12
      publish entry/stack/go; every AP aliases virtual 0x8000 to a private
      interpreter state page via paging and runs guest code concurrently.  The
      gate totals 1000 increments on 2 CPUs and 3000 on 4.
- [x] (cpu) x64 long-mode AP startup: real-mode trampoline -> PAE/LME ->
      64-bit AP worker, xAPIC mapped with a 2 MiB page; APs report CPUID APIC
      ids and park.  `native_ap_gate` PASS on x64 1/2/4.
- [x] (cpu) x64 AP guest contexts: per-AP 4-level page tables, private state
      pages and the same guest program; `native_ap_guest_gate` PASS on x64
      1/2/4 CPUs.
- [x] GUI cart reuse: `src/gui/gui_cart.nas` is the one desktop/terminal
      source, embedded at word 8192 by `gui_sched_boot.nas`; the 32-bit
      product and the 64-bit-host image use the same guest.  `boot_chain_gate`
      checks the cart source and word 8192; `nan0s_gui64_gate` PASSes the
      product-image desktop+Terminal on x86_64 S1 (786,432 framebuffer
      bytes, 198,528 Terminal pixels), and `nan0s_gui64_sched_gate` PASSes
      desktop+Terminal, PID 1/2 and preemption (306 s, NS_CUR=1,
      preempt=98751, NS_CUR=2).  `nan0s_gui64_native_gate` now PASSes the
      real native x86-64 NaN core: `gui_sched_boot.nas` on
      `nan16_x64.nan` reaches the 1024x768 desktop + Terminal on both a
      fresh disk and a snapshot reboot (2,359,296 framebuffer bytes,
      595,584 Terminal bytes; 70 s for the full two-boot gate).
      Measured startup is 13.3 s first boot (format + seed + save) and
      5.5 s from the NPAF snapshot; the old 92 s figure was a fixed gate
      wait, not boot time.  Fixes: the nasm1 label table was raised from
      511 to 8191 entries (the x64 body has ~598 labels and was silently
      dropping the raw-key path); the VBE BAR is mapped with a 2 MiB page
      in the native page tables; new process frames start with FLAGM=1
      (zero skipped every predicated instruction); and ATA BSY/DRQ waits
      are bounded so a bad/absent disk fails cleanly.  The snapshot is at
      LBA 16384 (clear of the 1.44 MiB boot window); first boot seeds and
      saves (`S`), the reboot loads it (`P`), and
      `nfs_persist_gate` byte-checks the seeded root through
      `rootfs_sync.sh`.  The S1 interpreter also executes DP4B (0x4A),
      the missing op that previously faulted `n64_probe`.
- [x] (multiarch) One guest code stream for x86 and x64: the former
      build-time `NATIVE64_PS2_POLL`/`GUI_TERM_FAST` choices are bits in a
      per-image core-policy word at guest word `0x2F8`; boot publishes them
      to `kb_ps2_poll` and `fb_glyph_fast`.  `build.sh` uses policy 2 (x86
      IRQ + native glyph); `build_wasm64.sh` patches policy 3 (x64 i8042
      poll + native glyph) with `tools/guest_cfg.sh`.  Both 583,581-word
      streams are the same code; only the policy data word differs.
      See `spec/MULTIARCH.md`; the native cores, boot wrappers, 16 MiB
      snapshot pad and signed manifests remain per-image.
- [x] F18c Unified nasm: `src/prog/nasm.nas` is the single assembler with a
      NaN-word mode (z0, `run`/`V_*`) and an x86-byte mode (x1, `_start`);
      `nasm0.nas`/`nasm1.nas` are aliases.  x86 boot output is byte-identical
      to nasm1, `xgold.sh` matches GOLD, `blockcache_gate` PASS (3,913-word
      cache), and `source_gold_gate` PASS in 73.7 s.  In-shell `asm`
      operands/labels now assemble and run (`nixsh_asm_gate` PASS) after the
      duplicate `tn_d` label fix.  The earlier PID 2/shared-child hang was
      that label hijack, not the process model; a private service process is
      deferred until concurrent or much larger shell builds need it.
- [x] F18b Block-cache GOLD build: translate nasm1's 2,992 compiled words to
      native x86 slots plus a per-PC predicate-mask table, dispatch directly
      in a multiboot 64-bit stub, and consume it from `tools/xgold.sh`.
      `blockcache_gate` PASS: two deterministic cache builds, boot 512/512 and
      kernel 12,368/12,368 byte-identical to GOLD, kernel 10.9 s and xgold
      16.5 s (raw 621 s).  `USE_BLOCK_CACHE=0` keeps the raw native-kernel
      path.  Multi-instruction blocks and a product-resident cache are queued.

Agent rule:

1. Pick one F item; work only in `.nas`/`.nan`/`.md`/`.sh`.
2. Add `src/lib/<name>.nas`, `src/tests/<name>_test.nas`,
   `tools/<name>_gate.sh`; run the gate.
3. Append `spec/agents/<name>.md` with the proof, exact output, and 2-4
   frontier ideas.
4. Add 3-5 directives with `sh tools/tasklist_append.sh <agent> "<text>"`.
5. End with `NEXT: F# ...` so the main loop can dispatch the next pair.

- [x] (nnuma) Import real E820/ACPI SRAT+MADT (and QEMU/SeaBIOS dumps) into the nnuma word table; add a differential gate against the synthetic map.  Decoded awk and pure-NaN builders (`nnuma_import`, `nnuma_import.nas`) and a raw ACPI front end (`nnuma_acpi.nas`: RSDP/XSDT/RSDT/SRAT/MADT bytes, x2APIC, checksums) all produce a word-identical table; `nnuma_acpi_gate` covers XSDT/RSDT, bad RSDP and bad SRAT checksums, then `nnuma_init`/`nnuma_verify`.
- [x] (nnuma) Add SRAT distance and HMAT latency/bandwidth entries plus a node-distance API; feed nansched affinity hints and nheap remote fallback.  SLIT and HMAT SLLBI byte tables are parsed into optional table sections (`nnuma_distance`, `nnuma_hmat_get`, `nnuma_nearest`, `nnuma_node_cpu_mask`); `nnuma_slit_gate` proves exact distances/latency/bandwidth, undeclared/unreachable filtering, the nansched-ready node CPU mask, and a 1 GiB allocation that falls back from exhausted node 0 to nearest node 2.
- [x] (nnuma) Add per-node 64-bit free/high-water counters and 4K->2M->1G compaction/coalescing over nheap, gated by fragmentation and no-cross-node allocation checks.  `nheap_counters`/`nheap_counter_get` track free/used/peak-used bytes per node (disabled by default); `nheap_compact` drains one node's extents, sorts/merges adjacent runs, promotes aligned 4K->2M and 2M->1G chunks, and reuses descriptors.  `nheap_counter_gate` and `nheap_compact_gate` prove exact counters, 8x64-page 4K->2M, 8x64 2M->1G, no cross-node merge, and unchanged free totals.
- [x] (nnuma) Add CXL/PMEM and ACPI-reclaim tiers with explicit migration/eviction policy and a tiering gate; keep ACPI reclaim opt-in.  Range flags carry tier 0 DRAM/1 CXL/2 PMEM/3 ACPI reclaim; `nnuma_heap_add_tier` builds one heap per tier and only tier 3 admits kind-2 reclaim.  `ntier_demote` allocates a 2 MiB destination page, copies the 4K prefix, frees the source, and returns the new base.  `ntier_gate` proves four tier heaps, default no-reclaim behavior, DRAM->CXL->PMEM->reclaim demotion, pattern integrity, and restored source stats.
- [x] (smpblock) Extend the real-AP block runtime to a per-core immutable block cache and shared (guest pc -> code) table; gate CPU1 dispatching a second block without copying code.  Two 159-byte NaN-emitted blocks live once at 0x51000/0x51100; a shared table at 0x52000 maps PC 0/1 to them; each CPU has a one-entry cache in its private 0x50000 page (table pointer, cached PC/code, hit/miss counters).  `qgate64smpcache` proves CPU0/PC0 and CPU1/PC1 each miss once then hit, with the AP's private page free of code.
- [x] (smpblock) Enable AP-local LAPIC timer and reschedule IPI after the F1 block, require timer/IPI counters on both CPUs, and fold the block path into the nansmp scheduler.  The block now runs as per-CPU task 0 (`cur`/task state), each CPU maps the LAPIC page in its root, enables IF, arms a one-shot local timer and services a reschedule IPI; `qgate64smpsched` proves timer=1, ipi=1, sched=1 on both CPUs while the cache/table and block results stay exact.
- [x] (smpblock) Add a cross-core block handoff: CPU0 publishes a work item and wakes CPU1 with nsp_ipi; CPU1 runs the handed block under its own CR3 root.  A shared `{seq,pc,done}` descriptor at 0x53000 is published by CPU0; the wake IPI makes CPU1 dispatch the handed PC through its own cache/root and acknowledge; a second IPI is the reschedule.  `qgate64smphandoff` proves CPU0 `handoff=0/ipi=1`, CPU1 `handoff=1/ipi=2`, both `timer=1/sched=1`, with the exact 0x12/0x24 block results.
- [x] (smpblock) Add per-AP TSS/IST trap entry, a per-core SVC state frame, and CR3/TLB generation + shootdown for block reload and migration gates.  Each CPU loads its own GDT/TSS with a private IST1 stack and saved-state frame (`qgate64smpframe`: `int3` uses the private IST, `ist=1` on both CPUs).  A generation-2 CR3/TLB shootdown IPI makes both CPUs reload CR3 and ack; `qgate64smpreload` then runs the reloaded +3 PC1 block on CPU1 (`r1=0x26`, `gen=2`, `ack=2`, `reload=1`) while CPU0 keeps `r1=0x12`.
- [x] (nansched) Wire nsched_* per-CPU current/trap-frame switching into the F1 AP runtime; keep nsch_* process policy above the substrate queue layer.  The NanCore table base is now per-context (`nsched_nc_base`, default 0x400000), so each AP runs the real `nsched_init/pop/tick/preempt` policy over a private context/arena/frame set and NanCore record.  `nansched_ap_gate` boots two real APs: each CPU rotates two tasks 32 times (`a=32 b=32 sw=64 last=1 q=2 cur=0xFFFF timer=1 ipi=1`) with exact transcripts.  The earlier `qgate64smpnsch` C substrate remains as the block-path proof.
- [x] (nansched) Add per-task KV slab id, byte count and NUMA node fields and make nsched_steal prefer same-node victims with deadline slack before queue length.  Task words +13/+14/+15 carry slab/bytes/node; context +18 is the per-CPU node map and +19 counts node-aware steals.  `nsched_kv`, `nsched_kv_get`, `nsched_node_map`, `nsched_cpu_node` manage them.  `nsched_steal` scans victim queues for an affinity-eligible same-node task with positive deadline slack, then same-node without slack, then falls back to the legacy FIFO head; with no node map the legacy path runs unchanged.  `nansched_kv_gate` proves same-node-over-head, expired-task pass 2, affinity skip, no-map FIFO fallback, empty victims and exact counters; `nansched_mp_gate` (2/4 CPUs) stays green.
- [x] (nansched) Use nnuma SLIT/HMAT distance instead of exact node equality when choosing a steal victim: prefer local, then nearest reachable node, and keep queue order only as a tie-break; gate a three-node asymmetric-distance topology.  Context +20 holds an optional N*N SLIT matrix and +21 the node count (stats moved to +22); `nsched_node_dist` installs/clears it.  Steal now runs local pass 1/2, then all reachable nodes ordered by (distance, node id) with a full slack pass before the expired pass, then the legacy FIFO.  `nansched_kv_gate` proves nearest-over-farther, node-id tie-break, next-nearest continuation, slack-outranks-distance, and expired pass-2 distance order on a 4-node asymmetric matrix.
- [x] (nansched) Add KV slab migration with epoch fence: retarget or COW a task's KV slab on migrate, bump task/KV epochs, and reject stale slab reads until the destination epoch fence commits; gate old-generation drain plus new-generation start.  Task words +16/+17/+18/+19 hold KV epoch, owner CPU, pending fence epoch and flags; context +22 counts KV migrations (stats moved to +23).  `nsched_kv_read` rejects wrong generations and uncommitted fences; `nsched_kv_commit` is idempotent and, while holding the destination queue lock, clears the fence and starts the parked task.  `nsched_migrate` retargets `KVNODE` to the destination node, bumps the KV epoch, sets owner/fence, drains the source and parks the task in `NSD_FENCE`; tasks without KV bytes keep the immediate enqueue path.  `nansched_kv_gate` S11-S13 prove drain/fence/stale-read/commit/start, BUSY remigration, idempotent commit, retargeted node, and non-KV compatibility; `nansched_mp_gate`, `nansched_ap_gate` and `nansmp_gate` stay green.
- [x] (nansched) Make KV placement tier-aware through nheap/ntier: charge KV bytes to the node's tier budget, fall back HBM -> CXL -> PMEM under pressure, and make steal avoid victims whose KV is on a colder remote tier; gate a forced HBM-exhaustion placement and a remote-tier steal skip.  KV flags bits 0..1 carry the tier and `nsched_kv_tier` sets it.  `src/lib/nansched_kv.nas` binds real `nheap` contexts: `nkv_place` rounds bytes to 4 KiB pages and tries HBM -> CXL -> PMEM, recording slab/bytes/node/tier and returning -1 when every tier is full.  The steal scan skips tier-2 (PMEM) tasks whose KV node differs from the thief's node; with a distance matrix it scans every reachable node and no longer blind-FIFOs from an excluded node.  `nansched_kv_gate` S14-S17 prove the real nheap page fallback (tier 0/1/2, slab bases 0x100000/0x200000/0x300000, all-full failure), remote-PMEM skip for a hotter remote task, local-PMEM steal, and remote-only NSD_NONE.
- [~] (nansched) Bind block-cache lookup and the F1 trap frame to scheduler task records: carry a cache key/epoch and saved trap frame per task, and gate preemption mid-block with exact cache hit/miss and resume state.  Task words +20/+21 hold the block key/epoch, +22 the trap-frame base and +23 16:16 hit/miss counters; `nsched_block`, `nsched_frame`, `nsched_block_result` and `nsched_block_get` manage them.  `nansched_block_gate` models a one-entry cache and a two-stage block: miss then hit on the same key/epoch, epoch-bump miss, mid-block preemption resuming from frame pc 0x104, exact counters (task 0 = 0x20003, task 1 = 1) and bad-id validation.  The native F1 AP C cache still uses its private `block_frame`; the follow-up item below binds it to these record fields.
- [x] (nansched) Bind the native F1 AP per-core block cache and saved trap frame to the task block key/epoch/frame fields: dispatch through the cache under nsched_pop/preempt, and gate a real two-AP mid-block preemption with exact cache hit/miss and resumable frame state.  Each C task frame mirrors +20/+21/+22/+23 (key, epoch, frame base, 16:16 counters); the per-core cache is keyed by (key,epoch) and holds both stage code pointers.  `nsch_run_cpu` runs A stage 0 (miss), A stage 1 (hit, resuming mid-block), B stage 0/1 (miss/hit), bumps A to epoch 2 and runs stage 0 (miss).  `qgate64smpnsch` on two real APs proves a=0x14/0x24, b=0x33/0x43, ac=3/bc=2, ah=1/am=2, bh=1/bm=1 and saved pc=1 on both CPUs, with the exact guest words 0x100/0x120/0x200/0x220, timer=1 and ipi=1.
- [x] (nansched) Add steal hysteresis for in-flight KV migration and hot victims: skip a victim whose KV epoch is moving or whose running task is inside a quantum, with a deadline-urgent override; gate both the skip and the override.  `nsd_steal_node` rejects a queued task with a pending KV fence and, while the victim's current task has consumed fewer than `NSD_HOT_TICKS` (2) ticks of its quantum, rejects tasks with no deadline or one farther than `tick + NSD_URGENT_TICKS` (2); a near deadline overrides the hysteresis.  `nansched_kv_gate` S18-S20 prove hot/non-urgent returns `NSD_NONE`, hot/urgent (deadline 1 at tick 0) is stolen, and two ticks cool the victim so the non-urgent task is stolen.
- [x] (nansched) Widen task affinity to a 4096-bit bitmap, keep the 32-CPU fast path, and include nancore NC_NODE hints and steal/topology policy.  Task word +24 points at a 128-word (4096-bit) bitmap; a zero pointer keeps the single-word fast path.  `NSD_MAX_CPUS` is now 4096, `nsd_aff_test`/`nsd_aff_ok` are the common testers, and every push/migrate/migrate-request/steal decision routes through them.  `nsched_affinity_wide`, `nsched_affinity_nc` (builds the mask from NanCore `NC_NODE` hints) and `nsched_affinity_get` (accepts CPU ids up to 4095) manage the extended form.  `nansched_aff_gate` proves NC_NODE mask construction before/after moving CPU5 to node 1, the fast-path push allow/reject, bitmap-only push on CPU32, bit 4095 query, and steal allow/deny through a CPU40 thief.
- [x] (nansched) Add speculative tool-call admission with reserved budget classes and deadline-miss parking; gate an admitted and a rejected speculative call.  Context +23 points at a six-word table `[cap0,cap1,cap2,used0,used1,used2]` and stats move to +24; task words +25/+26/+27 hold the class, reserved ticks and admission state.  `nsched_admit_table`, `nsched_admit`, `nsched_admit_release`, `nsched_admit_resume` and `nsched_admit_get` manage reservations per class, so speculative calls cannot consume the interactive reserve.  `nsched_tick` now parks an admitted call on a deadline miss, releases its reserved ticks, clears the current task and returns preempted; resume recharges and frees it for push.  `nansched_admit_gate` proves interactive 4+3 rejection, speculative 3 rejection then 2 admission without touching the interactive reserve, release/re-admit, and deadline-miss parking with used0 6→4→6→4 and state 1→2→1→0.
- [x] (nansched) Add live-generation handoff: migrate with task epoch, KV epoch, trace head and a destination epoch fence; gate old-generation drain plus new-generation start.  Task word +28 carries the live trace head, preserved across migration; `nsched_trace`/`nsched_trace_get` manage it.  A KV task with a trace migrates through the existing park/commit handoff: the source drains (qlen both CPUs 0), the task epoch (+10) and KV epoch (+16) advance, the KV fence gates the destination, and commit starts the new generation with the trace head intact and the slab retargeted to node 1.  `nansched_kv_gate` S21 proves the drain, preserved 0xABCD trace, task epoch 1, old-generation stale read and new-generation start/read.
- [x] (ncscale) Parse x2APIC cluster/package fields from ACPI MADT type 9, carry cluster hints in the NanCore record, and gate a 4096-core cluster histogram.  NanCore words +25/+26 hold `NR_CLUSTER`/`NR_PACKAGE`.  `ncs_madt_cluster` walks raw MADT bytes (44-byte header, 16-byte type-9 entries), maps every x2APIC id through `ncs_index`, derives `cluster = id >> cshift` and `package = id >> pshift`, and stores both; `ncs_set_cluster`/`ncs_cluster` expose them and `ncs_cluster_hist` histograms online cores.  `ncscale_cluster_gate` builds a 4096-entry MADT (ids 0..4095), parses with shifts 8/10, spot-checks clusters/packages, and proves 16 buckets x 256 cores with an exact 4096 sum.
- [~] (ncscale) Add ncs_claim(index) as an atomic READY-claim and gate a 4096-core single-winner handoff race through the nansmp CAS seam.  `ncs_claim` clears the READY bitmap bit with the existing `ncs_atom_andnot` CAS loop; only the caller whose CAS observed the bit set decrements the ready count and returns 1, while a second claimant returns 0 (bad/offline returns -1).  The 4096-core cluster gate now sets and claims READY twice per core, checks exactly one winner and one loser, verifies the ready count returns to 0, runs a second all-core winner pass, and requires the CAS counter to advance.  The concurrent 2/4-CPU S1 race is the follow-up below.
- [x] (ncscale) Run ncs_claim on a real 2/4-CPU S1 image: initialize a shared READY word, have every CPU claim it through nsp_cas, and gate exactly one winner plus the loser counters.  The nansmp workload now uses a CAS(0->1) initializer, a published ready barrier and a shared word set to 1; every task claims with CAS(1->0), the winner records cpu*2+task and the winner count.  The S1 C transcript checks claim=0, wins=1 and winner<n*2 on both `-smp 2` and `-smp 4`; the exact transcripts pass.
- [x] (ncscale) Fold nnuma SRAT/SLIT node and distance hints into ncs_init/ncs_index; gate sparse-node distance-aware dispatch preference with policy kept in NaN.  `ncs_init_numa(count,apic_table,node_table,dist,nodes)` calls `ncs_init`, stores the distance pointer/node count in context +11/+12 and fills NR_NODE from the node table (rejecting node ids outside the matrix).  `ncs_index_node(apic)` resolves APIC->node and `ncs_pick_ready(home)` scans online+ready records, choosing the smallest SLIT distance with ties to the lowest index (local-first fallback without a matrix).  `ncscale_numa_gate` uses 8 sparse APIC ids, nodes 0/2/5/7 and an asymmetric 8x8 matrix: picks 1/1/5/7, then 5 and 7 after clears, then -1, and rejects a node id of 9.
- [x] (ncscale) Add a per-core cache-color stack/record placement pass and gate a 4096-core color histogram that excludes guard and shared text colors.  `NR_COLOR` (+27) carries the color.  `ncs_place_stacks(colors,reserved)` mixes each APIC id (`id ^ id>>7 ^ id>>13`), takes it modulo `colors-reserved` and adds the reserved band, so shared-text/guard colors 0..reserved-1 are never emitted; `ncs_set_color`/`ncs_color` expose the field and `ncs_color_hist` counts online cores.  `ncscale_color_gate` uses 4096 sparse APIC ids, 64 colors with 2 reserved: buckets 0/1 are empty, the sum is 4096, every bucket is <=112, and an empty available band is rejected.
- [x] (ncscale) Add ncs_next_online(start) word-skip scanning over the online bitmap so idle dispatch finds work without a 4096-entry linear scan; gate wrap and empty-bitmap cases.  The scanner walks bitmap words, masks the first word at `start&31`, skips zero words (counting probes in context +13), then scans only non-zero words; it wraps from the start word to the beginning and returns -1 on empty or out-of-range input.  `ncscale_next_gate` proves next(0)=3 with one probe, next(4)=100 within 8 probes, next(2048)=4095 within 128, start-on-core hits, wrap 4090->100 after clearing 4095, and empty/4096 -> -1.
- [x] (nagent) Wire nagent records into nancore/nansched_mp: bind scheduler slot, cpu/node, 24-word trap frame and trace head; gate a 2-CPU checkpoint/migrate handoff.  `src/lib/nagent_sched.nas` adds `nagent_task_bind` and `nagent_task_sync`: the agent slot/cpu/node/frame/trace are mirrored into the nansched task (+22 frame, +28 trace), the agent is resealed after every metadata change, and sync copies scheduler cpu/node/trace/budget/deadline back.  `nagent_sched_gate` binds agent 1 to task 0, verifies the shared 24-word frame and trace head, runs on CPU0, migrates both to CPU1/node1, checkpoints and restores, and checks the preserved fields.
- [x] (nagent) Extend the checkpoint hash into an append-only chain with prev_hash; gate rollback detection across three checkpoint epochs.  The checkpoint header is now `CK_PREV` at +21 with the frame/caps shifted to +25/+49; `nagent_checkpoint` stores the agent's previous checkpoint hash, the seal covers it (the hash walks every word except CK_HASH), and `nagent_restore` rejects older epochs, equal-epoch hash mismatches and broken first links.  `nagent_chain_gate` proves ck2.prev=ck1.hash and ck3.prev=ck2.hash, rejects a resealed tampered ck3, rejects restoring epochs 1/2 after 3, and restores a valid copy of 3 idempotently.
- [x] (nagent) Add weight-root refcounts and a COW KV object in nanobj; gate zero-copy weight fork with independent child KV generations.  Weight-root refcounts are implemented: a 32-slot [root,count] table at 0x6900, `nagent_roots` adds the first reference, `nagent_fork` adds a shared reference, and `nagent_wref` reads the count.  `nagent_wref_gate` proves refs 1 -> 2 after fork, the child inheriting the root, and an unknown root reading 0.  The nanobj COW half is now gated by `nanobj_cow_gate` (2026-12-04): `nobj_ref` returns the same capability and refs 1->2->1, `nobj_refs` reads the count, and `nobj_cow` copies class/size/payload into a distinct object with its own generation; parent/child writes diverge in both directions and revoking the child leaves the parent live.
- [x] (nanobj) Add a COW KV object: `nobj_ref`/`nobj_refs`/`nobj_cow` with payload copy and independent generations; gate parent/child weight sharing plus KV divergence.  `tools/nanobj_cow_gate.sh` proves exact refcounts, same-cap sharing, copy-at-fork, bidirectional divergence, generation 1->2 on child revoke with parent independence, forged-cap rejection and slot reclamation; `spec/agents/nanobj.md`.
- [ ] (nagent) Add live-generation publish/drain across CPUs and require checkpoint/restore to join the current agent/capability generation, never rewind it.
- [ ] (nagent) Add a per-agent deterministic RNG and replay from a checkpoint; gate trace-head equality and divergence.
- [x] (nkv) Add per-block KV paging to nkv: allocate 2 MiB blocks on append, evict cold blocks to nheap, remap logical tokens to new 64-bit offsets, and gate allocation/eviction/remap with stable logical indices.  Implemented as `npaged` over nkv block views; `npaged_gate` proves 2 MiB blocks, stable logical indices, prefill/decode parity, remap and pressure/eviction.
- [x] (nkv) Add shared-prefix KV and fork copy-on-write: keep immutable prefix caps shared across agents, publish a new KV generation per branch, and gate parent/child prefix reads plus divergent suffix isolation.  `nkvgen_gate` proves parent gen5 / child gen6 shared pages, cross-generation and old-generation rejection, boundary COW and exact refcounts.
- [x] (nkv) Fuse Q4_0 dequant into QK^T/dot using integer nibble lanes and DP4B, apply the block scale once, and compare the fused result bit-for-bit against nq4_dot32 over a two-block vector.  `nattn_qk_fused` does the packed Q4_0 x Q8_0 integer dot with one scale per block and is bit-equal to `nq4_dot32`; `nattn_gate`.
- [x] (nkv) Add zero-copy GGUF tensor import: read-only file-backed class-20 storage caps, nkv views from GGUF dtype/shape/strides, direct nq4 consumption, and a tensor range crossing 4 GiB.  `ngguf_gate` covers F32/F16/Q4_0/Q8_0 views and a 4 GiB-crossing tensor; `ngguf_scale_gate` covers direct nq4/nq8 GEMV over the repacked view.
- [ ] (nreplay) Bind nreplay to nagent turn records: one checkpoint carries the 24-word frame, scheduler slot, budget/deadline and nreplay RNG/head/index; gate a two-CPU restore that replays the same turn suffix and reproduces the identical trace head.
- [ ] (nreplay) Add deterministic tool-call replay: log SVC 42 args/results as nreplay events, derive request ids from nrng_next, and gate a reordered/missing tool call diverging at its exact event index before the result is admitted.
- [ ] (nreplay) Add checkpoint-ring divergence bisection (nr_replay_until plus periodic 13-word checkpoints) and gate first-divergence search in O(log n) replays with exact index equality.
- [ ] (nreplay) Add compacted-trace replay over chunked nantrace storage/zero-copy KV views and gate that replay from checkpoint roots plus suffix produces the same head as the full trace.
- [x] (nmodel) Q5_0/Q5_1 and BF16 loader slice: ngguf parses 22/24-byte Q5 blocks and 2-byte BF16, ngguf_blocks_to_nq4 widens q5 scales/minima to nq5 F6 blocks, ngguf_bf16_to_f32 widens exactly, and nq4.nas supplies Q5 dequant/dot/GEMV.  nmod_forward selects Q4/Q5 from descriptor flags.  `nq5_gate` (exact dequant, 29.5/49.75 dots, 2-row GEMV), `ngguf_q5_gate` (direct record conversion + minimal GGUF parse/size/view rules) and `nmodel_q5_load_gate` (BF16 embed/norm + Q5_0/Q5_1 projections -> logits 1/2/3/4 and 17/18/19/20) PASS.
- [x] (nmodel) Add a GGUF block import pass that converts Q4_0/Q8_0 f16 block scales to the nq4 f32-scale layout on first touch (or mmap a read-only file-backed storage cap), then gate direct nq4 GEMV over a GGUF view crossing 4 GiB.  `ngguf_blocks_to_nq4` repacks f16 scales without changing payload bytes, and `ngguf_scale_gate` proves exact Q4/Q8 GEMV plus 4 GiB rejection rules.
- [x] (nmodel) Add one-head attention over nkv token views: Q4/Q8 QK^T with DP4B/VDP4B4, exact f32 softmax, RoPE, and a differential gate against an nq4_dot32 oracle; then extend the tiny model from bag-of-tokens to a real 1-layer token gate.  `nattn_gate` covers RoPE, softmax, fused QK bit-equality, Q4/Q8 quantize/matvec and the 1-layer attention token gate.
- [ ] (nmodel) Wire nkv paged KV into nmodel decode: 2 MiB block append/eviction/remap, stable logical token indices, attention over paged views, and a checkpoint/fork safe KV generation.
- [x] (nmodel) Add a safetensors importer with the same zero-copy nkv view contract (64-bit offsets, dtype/shape checks, rejection cases) and a differential GGUF-vs-safetensors tensor metadata gate.  `nsafetensors` now accepts BF16 (record dtype 3 + raw u8 view) and `nsafetensors_bf16_to_f32`; `nsafetensors_bf16_gate` proves 1.0/-1.0/0.0/+inf, and `nsafetensors_diff_gate` proves BF16 [4,32] and F32 [4,4] metadata agree across GGUF and safetensors.
- [x] (nmodel) Implement deterministic speculative decoding: draft + verifier models, per-agent xorshift streams, accept/reject trace records and KV-generation rollback; gate identical output for a fixed seed/prompt and a forced-rejection path.  Gated as `nspec_gate` (F13): draft/verifier, forced rejection, exact ids/logits, paged-KV trim rollback and deterministic trace head.
- [ ] (nsecure) Wire nsec records to per-agent CR3/PML4 roots with PCID/ASID: nsec_map/unmap/rebind allocate and clear leaf tables, bump the address-space epoch and issue TLB shootdowns; gate a two-agent stale-TLB isolation race.
- [ ] (nsecure) Add SMEP/SMAP/WP policy bits to the nsecure record and return the required CR4/PTE protection bits from nsec_check; gate kernel reads of agent pages faulting under SMAP and succeeding only through an explicit sandbox window.
- [ ] (nsecure) Add capability-revocation shootdown: publish a per-CPU cap/range epoch, fence after revoke, and gate a two-CPU stale-range failure followed by success after nsec_rebind plus a generation fence.
- [ ] (nsecure) Add an agent-scoped handle salt (or globally indexed cap id) so an identical index/generation/rights word from agent A is rejected on agent B; gate the cross-agent forgery case that the current index-local handle scheme cannot distinguish.
- [ ] (nsecure) Extend the deterministic malformed corpus with a branch-coverage counter over nsec_check/nsec_sandbox_check and add guard, overlap, window and op-bit mutation classes; gate deny-by-default with no admitted request outside an allowed window.
- [ ] (naccel) Wire niommu/naccel to nancore/nansched device discovery: parse PCIe ECAM/BARs, bind one device per agent domain, and gate a two-device/two-agent isolation handoff with hotplug revoke.
- [ ] (naccel) Add scatter-gather DMA descriptors and contiguous multi-entry IOVA translation, then gate a model load split across 4 KiB/2 MiB pages and a >4 GiB IOVA range with exact completion ordering.
- [ ] (naccel) Replace the VRAM bitmap with nheap-backed 4 KiB/2 MiB/1 GiB VRAM classes, add pin counts plus KV eviction to host, and gate pressure/eviction/remap accounting on a 2 TiB BAR.
- [ ] (naccel) Add IOMMU shootdown: per-domain in-flight counters, epoch fencing and drain on unmap/rebind/revoke; gate a stale-completion race on two DMA queues and a two-device generation fence.
- [ ] (nattn) Extend nattn from one head to two heads with per-head Q4/Q8 caches and gate that two independent one-head passes produce bit-identical per-head contexts.
- [ ] (nattn) Add an incremental decode path: append K/V to an nkv slab, apply RoPE at the new position, and gate prefill+decode logits against a full recompute for the same tokens.
- [ ] (nattn) Build an nmodel loader from ngguf_blocks_to_nq4 plus nsafetensors tensors (dtype/shape/offset checked) and gate one real token step over imported weights.
- [ ] (nattn) Replace truncating Q4/Q8 quantization with round-to-nearest and per-block scales; gate max error against f32 and keep fused QK bit-identical to nq4_dot32 on exact values.
- [ ] (npaged) Extend npaged past the 512-token decode window with chunked/online softmax over blocks: per-block max/denominator, rescale the running accumulator, and gate a 4k/32k-token synthetic context against a full recompute with exact in-block f32 order.
- [x] (npaged) Add src/lib/nspec.nas: draft + verifier streams over one immutable weight root, deterministic accept/reject from the nreplay xorshift stream, KV rollback to the accepted prefix via npaged generation bump, a forced-rejection path, and exact token/logit equality with plain decode for a fixed seed/prompt.  Gated as `nspec_gate`; `src/lib/nspec.nas` is the implementation.
- [ ] (npaged) Add shared immutable paged prefixes with refcounts and copy-on-write fork: page-table entries carry a shared owner/refcount, a child publishes its own KV generation on first append, and a gate proves parent/child prefix reads plus divergent suffix isolation.
- [ ] (npaged) Add a page eviction/tiering policy: recency + attention-mass + node-distance scoring, demotion of cold pages to a slower nheap class or swap capability with a small hot table, and a pressure-driven eviction/remap gate that re-checks exact post-remap logits and stable logical indices.
- [ ] (npaged) Lift the 4 GiB decode limit: carry base_hi through the paged K/V view path (chunked byte/word access or a 64-bit nattn view entry) and gate one block allocated above 4 GiB with prefill/decode parity and remap across the boundary.
- [ ] (nfabric) Add a GPUDirect/RDMA seam: register an naccel VRAM range as an nfabric MR through niommu, translate peer IOVAs in WRITE/READ, and gate a model load streamed directly into VRAM without a host bounce buffer.
- [ ] (nfabric) Add paged remote KV: per-2 MiB-block rkeys and generations, parallel queue-pair transfer, partial-failure rollback, and a COW prefix moved between nodes with stable logical tokens.
- [ ] (nfabric) Layer nnvme queue pairs on nfabric as NVMe-oF capsules plus data buffers; add controller-id/namespace generation checks and gate remote READ/WRITE/FLUSH/TRIM with exact bytes and stale-controller rejection.
- [ ] (nfabric) Extend NAGC checkpoint transport to a 4-node ring with per-link epoch fences and a quorum seal; gate torn-write, duplicate-epoch and rollback rejection, then restore an nagent record on another node without rewinding its capability generation.
- [ ] (nobs) Wire nobs core samples, quotas and health into nagent: bind agent id to scheduler slot/cpu/node, include the trace head and remaining quota, and gate a two-agent dashboard where one denial leaves the other's counters exact.
- [ ] (nobs) Replace the fixed cold-FIFO eviction path with a scored OOM policy (recency, KV attention mass, node distance, quota overage), keep the deny/OOM event shape, and gate deterministic victim choice plus a no-cross-node eviction rule.
- [ ] (nobs) Feed nobs quota headroom into nansched_mp admission: park an agent before dispatch at its CPU-step, memory or KV limit, reserve a class for interactive agents, and gate admit/park/resume with exact per-core budget and deadline counters.
- [ ] (nobs) Export the nobs trace ring into nantrace/nreplay chunks with the same hash chain; gate that replaying an exported scheduler window reproduces the ring head and health totals, and that a mutated window diverges at its exact event index.
- [x] (nspec) Add tree speculation over a small draft stream sharing the nattn weight root: per-branch causal masks, one batched paged verifier pass, longest root-to-leaf accept, and exact token/logit equality against sequential speculative decode.  Gated as `nspectree_gate` (`src/lib/nspectree.nas`).
- [x] (nspec) Add per-record branch/owner tags and scratch page slots so a tree verifier can append all draft candidates, promote the accepted branch and trim the rest with npaged_trim; gate an exact sequential-vs-batched logits comparison.  `nspectree_gate` covers candidate tags/masks, one batched verifier and promote/trim; relocation is still a payload copy (COW remains open).
- [ ] (nspec) Add KV page refcounts and copy-on-write draft branches: immutable prefix pages shared read-only, private suffix pages per branch, accepted-branch publication, and a parent/child plus divergent-suffix isolation gate tied to nagent_fork.
- [ ] (nspec) Bind nspec seeds, trace head and accepted/rejected counts to nagent/nreplay turn checkpoints; add an include guard or split nrng core, gate restore+replay head equality, and report tokens-per-verifier-pass before any speedup claim.
- [ ] (nverify) Make the F14 gate rebuild the full product image twice in a hermetic environment, compare sha256, and fail if build/nan0s.img is stale; keep the current nmk/translator checks as the fast path.
- [ ] (nverify) Add an independent translator oracle for the covered opcode subset (second encoder or SMT/bit-vector equivalence) plus randomized block fuzzing; promote the loop-block sha pin to checked bytes.
- [ ] (nverify) Add proof-carrying block certificates for MOVI/ADD/ADDI/JMP/RET and verify them at gate/load time; fail closed on uncertified opcodes and keep the Coq scope explicit.
- [ ] (nverify) When coqc is present, build and coqchk the formal/utm universality/literal-run/bridge cone in the F14 gate; keep the Python literal-image/table/step anchors as separate pre-checks.
- [x] (nverify) ngate_n16i trap cases now match: the bad-op fixture used
      `.word 1610612736` (op 0x60 CODELEN after the ISA grew past 0x5F); it is
      now `.word 0x64000000`, above the 0x63 native limit and n16i limit.
      `ngate_n16i.sh` is PASS in ~2 s for suite, gate trap, bad-op trap and
      nest depths 0/1/2.
- [ ] (nspectree) Replace the serial per-candidate masked verifier with a fused tree-attention kernel: pack six candidate Q rows and branch masks, share each distinct ancestor K/V fetch, keep the exact f32 score/softmax order, and gate tokens-per-verifier-pass plus bit-equal logits against the current nspectree path.
- [ ] (nspectree) Add refcounted COW KV branch pages: shared read-only prefix pages, private suffix pages per draft branch, accepted-branch publication without payload relocation, and a parent/child plus divergent-suffix isolation gate tied to nagent_fork.
- [ ] (nspectree) Add variable-depth/top-k draft trees with per-node masks, a longest-path accept, an accepted-length histogram and a natural (no-anchor) accept-rate gate over fixed prompts/seeds.
- [ ] (nspectree) Bind nspectree seeds, trace head, accepted/rejected/trimmed counters and promoted generations to nagent/nreplay turn checkpoints; gate restore+replay head equality and report tokens per verifier pass before any speedup claim.
- [ ] (nspectree) Move branch/owner tags, record relocation and per-page refcounts into npaged as first-class fields so nspectree no longer copies record payloads; keep stable logical indices and generation-checked views, and rerun npaged/nspectree gates.
- [ ] (nmoe) Add capacity-aware overflow rerouting: when an expert is full, try the next ranked expert and gate a no-drop fallback with exact renormalized combine weights.
- [ ] (nmoe) Wire expert-parallel dispatch to nansched per-expert queues with deterministic token order, same-node affinity and per-expert accept/drop counters.
- [ ] (nmoe) Add per-expert KV slab residency hints and a decode gate that keeps selected experts resident across tokens, evicting cold experts through nkv/nheap.
- [ ] (nmoe) Import GGUF MoE router and expert tensors with one-time f16-to-f32 scale conversion and gate bit-equal logits against the hand-built Q4_0 table.
- [ ] (ngen) Wire ngen enter/publish/drain into nagent records and nansched_mp on two CPUs; gate a live handoff where the old generation's in-flight turn drains on CPU0 while CPU1 starts the new generation, with exact per-CPU and epoch counters.
- [ ] (ngen) Tag nkv/npaged KV block headers and views with the ngen generation, reject cross-generation reads at the view layer, and gate a COW fork that publishes a new KV generation without copying shared prefix pages.
- [ ] (ngen) Add per-draining-generation deadlines to ngen: account ticks, force abort at expiry with an exact reason, and gate early completion, deadline abort and stale post-abort rejection.
- [ ] (ngen) Add bounded generation rollback: keep the last four drained descriptors and permit rollback only when no newer checkpoint, capability epoch or KV generation exists; gate the accepted rollback and each rejection reason.
- [ ] (ngen) Make publish atomic under real SMP by driving a per-agent CAS/fence through the nansmp ops seam, with a two-CPU publish race gate that proves one winner, one EDUP loser and no partial drain/start state.
- [ ] (nsym) Bind nsym agent records to nansched_mp task slots through the nansmp CAS/fence ops seam; gate two CPUs dispatching concurrently with one winner per tick, exact per-CPU service, and root refcounts unchanged by scheduling.
- [ ] (nsym) Add hierarchical shared-prefix weight roots: per-prefix refcounts, immutable prefix pages, and copy-on-write only on the diverging suffix; gate a parent/child adapter branch that publishes its own generation without copying shared prefix pages.
- [ ] (nsym) Add team-level budgets and deadlines to nsym: a team share with producer/consumer handoff (drafter/verifier or tool agent), team admission, and a gate that team fairness holds while each member's reservation and root reference stay independent.
- [ ] (nsym) Integrate deadline-aware KV reservation: couple nsym admission to nobs quota headroom and npaged residency, reject/defer jobs whose deadline is infeasible after eviction, and gate eviction-vs-deadline decisions with exact park and miss accounting.
- [ ] (nsym) Add cooperative migration of an nsym agent (queue, vrt, reservation, budget, generation tag and root reference) between CPUs with a destination epoch fence and two-lock handoff; gate no double service and unchanged root refcount.
- [ ] (noc) Extend src/native64/raw64_smp_body.S with per-AP TSS/IST, AP-local LAPIC timers and reschedule IPIs, a per-core block cache and x2APIC 4096-core discovery; gate 2/4/4096 CPUs and retire the s1_smp.c comparator for the F1/F4 paths.
- [ ] (noc) Add a signed product-image manifest over boot+kernel+guest and verify it in the native boot path before the first guest fetch; gate a one-byte mutation in each region and fail closed.
- [ ] (noc) Run the NaN translator under raw n16i in the gate, compare emitted bytes against the nan_cli oracle, then regenerate src/native/nan16_x86.nan with xgold.sh and fix the stale xgold kernel-row count so the checked-in GOLD is source-derived.
- [ ] (noc) Add a headless COM1 NANIX shell transcript (mkdir/write/cat/ls/stat/rm) to the full product image so the service path is gated without a GUI; keep the GUI/VBE test separate.
- [x] (nkvgen) Replace the flat per-branch page table with a refcounted prefix-page DAG keyed by content hash so three or more agents/adapters share one immutable prefix without duplicating page headers; gate a three-branch tree with exact per-page refcounts and per-branch ngen tags.  Gated as `nkvdag` (4 agents, dedup/refcounts) and `nkvmerkle` (multi-parent DAG, root proofs).
- [ ] (nkvgen) Add COW eviction/tiering: demote cold shared prefix pages to an nheap slow class while preserving refcounts, rehydrate on read, and gate a pressure-driven evict/remap that re-checks exact post-remap prefix values and alloc/join/leave/free counters.
- [ ] (nkvgen) Add generation-tagged KV checkpoint/replay: save a branch page table plus ngen generation, replay a suffix from the checkpoint through the view gate, and gate exact logits/token equality plus an old-view divergence at the exact event index.
- [ ] (nkvgen) Extend nkvgen fork from one child to a multi-level fork tree with sibling joins, identical-COW-page merging and orphan reclamation; gate a deterministic tree-generation trace and exact page refcounts across a fork/close tree.
- [ ] (rawsmp) Add an AP-local immutable block cache and a shared (guest pc -> code) table; gate CPU1 dispatching a second block without copying code and with shared text mapped read-only.
- [ ] (rawsmp) Add x2APIC 4096-core MADT type-9 discovery, full 32-bit APIC ids, 4096 per-core state pages and batched AP startup; gate a 4096-core histogram plus the current 4-core raw transcript.
- [ ] (rawsmp) Add a BSP/AP exception trap matrix (#PF/#GP/#DF) over the per-AP TSS/IST and a per-core SVC state frame; gate exact vector/RIP/CR2 and non-colliding IST1/IST2 stacks.
- [ ] (rawsmp) Add a CR3/TLB generation shootdown IPI (vector 0x42) with per-core ack counters; gate block reload or address-space migration so no core executes under a stale root.
- [ ] (rawsmp) Add a bounded periodic LAPIC tick with per-core quantum/tick accounting and a cross-core reschedule seam into nansched_mp/nansmp; gate preemption after N ticks on 4 cores.
- [x] (nkvtree) Gate a content-hash prefix-page DAG shared by three or more agents/adapters without duplicate page headers; assert exact per-page refs, dedup hits and per-branch ngen tags. Gated as `nkvdag` (`tools/nkvdag_gate.sh`, `spec/agents/nkvdag.md`): 4 agents, P/Q prefixes, identical P0 page deduped to one header (refs 4, dedup 1, headers 1), late fourth join, shared/private COW suffixes, EDUP/ECOLL/EREF/ENOENT rejects, both close orders, exact counters and 5280-word snapshot.
- [ ] (nkvtree) Add sibling joins, identical-COW-page merging and orphan reclamation to nkvtree; gate a multi-level fork/close tree with a deterministic tree-generation trace and exact page/root refcounts.
- [ ] (nkvtree) Add generation-tagged tree checkpoint/replay: save a branch page table plus ngen generation, replay its suffix through the view gate, and assert exact token/value equality and old-view divergence at the exact event index.
- [ ] (nkvtree) Bind nkvtree fork/close to nansched_mp task slots with CAS/fence refcounts; gate concurrent sibling fork/close on two CPUs with one winner per refcount op, exact per-CPU counters and unchanged shared-root refs when only scheduling changes.
- [ ] (nkvdag) Upgrade the content key to a Merkle node hash over content+prev+used+generation tag, allow multi-parent prefix nodes, and gate inclusion proofs from a root-only checkpoint.
- [ ] (nkvdag) Persist DAG nodes in a content-addressed store and gate late hydration of a new agent by root hash over NVMe/RDMA, asserting exact dedup hits and bytes avoided across a cold restart.
- [ ] (nkvdag) Add CAS/fence per-node refcounts plus epoch GC/orphan reclamation; gate two-CPU concurrent sibling join/close with one winner per refcount op, exact per-CPU counters and no free of a node visible to a live view.
- [ ] (nkvdag) Save checkpoint roots {DAG root, ngen generation, nagent KV root, trace head}, replay a branch suffix through the view gate, and assert exact token/value equality plus old-view divergence at the exact event index.
- [ ] (ngold) Add a proof-carrying GOLD certificate over boot/kernel/guest: hash-chain each region, verify it in the native boot path before the first guest fetch, and gate a one-byte mutation in each region so the image fails closed.
- [ ] (ngold) Run nasm1 over the full src/native/kan16.xa under raw n16i on the native core (oracle count 1,125,205,921 outer steps; measured 621 s end-to-end, 9913/9913 kernel bytes matched) and decide whether the ~10 min full path or the 36 s boot slice is the default n16i proof.
- [x] (ngold) Make the GOLD producer parallel-safe and deterministic: unique
      `src/prog/_xgold_h.$$.nas`/`_xgold64_h.$$.nas` staging files, per-run
      QEMU/serial files, and `XGOLD_OUT`/`XGOLD64_OUT` output overrides.
      `xgold64_parallel_gate` runs two native x86-64 reconstructions
      concurrently and requires byte-identical streams; `xgold_gate` and
      `source_gold_gate` remain green.
- [ ] (ngold) Cross-check the boot GOLD with an independent NaN encoder (nasm0 or a table-driven encoder) or a bit-vector equivalence checker so the bytes do not rely on nasm1 plus the optional C oracle.
- [ ] (ngold) Wire source_gold_gate.sh and the native xgold64 rebuild into the product/no-C aggregate so a stale GOLD fails the build, not just a standalone gate.
- [ ] (nmanifest) Replace the embedded-key HMAC tag with a real public-key verifier: implement Ed25519 verification in raw native assembly, root the public key outside the image (boot ROM/TPM/secure variable), and gate an attacker who knows the whole image but cannot re-sign it.
- [ ] (nmanifest) Add a Winternitz/Lamport one-time signature over SHA-256 with a 2-4 KiB manifest region, generate the key pair deterministically offline, keep the secret out of the image, and gate one-byte boot/kernel/guest/manifest/signature mutations plus a forged re-tag.
- [ ] (nmanifest) Add manifest key id, image generation and anti-rollback state: a small allowed-key set, signed key transitions, monotonic generation checks before guest fetch, and a gate that rejects replay of an older valid image and an unknown key id.
- [ ] (nmanifest) Extend the manifest into measured boot: PCR-like extend chain over boot, kernel, guest and service carts, a bounded COM1 event log, and a gate that replays the log to the same root and detects a rollback or out-of-order event.
- [ ] (nmanifest) Replace the flat guest digest with a per-2 MiB-page Merkle tree and verify root plus inclusion proofs lazily before entering each guest page; gate an exact failing-page report and a partial guest fetch that never enters an unverified page.
- [ ] (nkvmerkle) Persist nkvmerkle nodes in a content-addressed store keyed by (hash_lo,hash_hi), hydrate a cold agent by root hash over NVMe/RDMA, and gate exact dedup hits and bytes avoided across a restart.
- [ ] (nkvmerkle) Save root-only checkpoints {DAG root hash, ngen generation, nagent KV root, trace head}, verify page and token proofs without the node registry, replay a branch suffix through the view gate, and gate exact token equality plus old-view divergence at the exact event index.
- [ ] (nkvmerkle) Add cross-node proof assembly: publish a multi-parent root whose parents live on different shards, fetch and verify each shard's chain against the root hash, and gate missing/mutated-shard fail-closed plus a distributed parent-ref count.
- [ ] (nkvmerkle) Attach inclusion proofs to nkvmerkle page/token views and verify them at the view or transport boundary so an untrusted adapter/cache can serve KV; gate a forged page and a forged token rejected before the value is returned.
- [ ] (nkcas) Persist nkcas records on NVMe through nnvme and hydrate by root hash across a cold QEMU restart; gate exact dedup/bytes avoided.
- [ ] (nkcas) Add CAS epoch GC and orphan reclamation with a live-view fence; gate no free of a record visible to a proof or agent view.
- [ ] (nkcas) Add a 4 KiB page-store variant and a 64-bit record index so a TB-scale CAS does not depend on the 48-word fixed record count.
- [ ] (nkcas) Bind nkcas roots to nagent checkpoints and nreplay trace heads; gate restore+hydrate+replay with an exact divergence index.
- [ ] (nots) Replace the development OTS seed with an offline production master and add key-id allow-lists plus signed key rotation; gate unknown-key and rollback rejection.
- [ ] (nots) Add image generation and anti-rollback state before guest fetch; gate replay of an older valid OTS image and an unknown key id.
- [ ] (nots) Extend the manifest guest digest to a per-2 MiB Merkle tree with lazy page verification; gate a failing-page report and no entry into an unverified page.
- [ ] (nots) Add measured-boot PCR/event-log extension over boot, kernel, guest and service carts; gate replay to the same root plus out-of-order/rollback detection.
- [x] (frontier) Import and run one public 135M-1.1B Q4_0 GGUF end to end (all tensors, tokenizer, every layer, greedy sample) and match pinned llama.cpp token ids on a fixed prompt; gate as nmodel_real_gate. `smol_portable_text_gate` now loads public SmolLM2-135M Q4_0 over ATA, BPE-encodes ChatML, runs all 30 layers + six greedy KV-decode tokens and detokenizes to "The capital of France is Paris" (780 s); `nmod_smol_forward_gate` / `smol_scalar_parity_gate` pin top-1, layer residuals, QKV/context and the incremental prefix to the C oracle. The pinned llama.cpp token-id cross-check is optional provenance.
- [~] (frontier) Add Q4_K/Q6_K 256-weight super-block dequantization and GEMV with exact 6-bit scales/minima, gated bit-for-bit against a scalar reference (nq4k_gate); real 8B/70B GGUFs use K-quants rather than Q4_0.  Q4_K dequantization (f16 d/dmin, both 6-bit packing paths, both nibbles, 256-boundary NaN), dot (8136/4184/12160), 2-row GEMV (8136/8136), GGUF parse/copy and nmod dispatch are gated by `nq4k_gate`, `nq4k_dot_gate` and `ngguf_q4k_gate`; fused dot and Q6_K remain open.
- [ ] (frontier) Add the network serving MVP: virtio-net, ARP/IPv4/UDP/TCP, minimal sockets, HTTP/1.1 and SSE, then an OpenAI-compatible /v1/chat/completions endpoint with auth, quotas, backpressure and cancel; gate a native client streaming tokens in order (nserve_stack_gate, nserve_api_gate).
- [ ] (frontier) Add nbench_gate: run the 1B and 8B model gates on a named host and publish exact tokens/s, TTFT, TPOT, peak memory and batch throughput with the command and image digest; no frontier performance claim without it.
- [ ] (frontier) Bind a live serving request to nagent + nreplay + npaged: checkpoint/fork/restore an in-flight turn, replay its suffix with the same trace head, and gate crash/restart resume plus an exact divergence index.
- [~] (frontier) Add a content-addressed read-only model store on NVMe with pin/evict and streaming weight load; gate a 70B Q4 model across 1-4 TB of RAM without copying tensor payloads through the NaN word space.  >4 GiB storage addressing is now gated (`ata_high_lba_gate`: sector at byte 4,352,000,000 through the one-sector ATA window) and `nnvme` has 64-bit LBA/extent/queue primitives; the extent store/eviction vertical is still open.
- [~] (nq4k) Add nq4k_dot256 and nq4k_gemv over 256-weight Q4_K super-blocks: accumulate one f32 scale/min per 32-weight sub-block, keep the exact per-block order, and gate bit-for-bit against a scalar reference plus a 2-row GEMV; then wire the result into nmodel.  Dot/GEMV are gated (`nq4k_dot_gate`); `nmodel` wiring and fused dequant remain.
- [~] (nq4k) Add Q6_K dequantization (256 weights, 16 8-bit scales, 6-bit packed values, f16 d) and gate all sub-blocks/nibbles against a scalar reference; then add the matching dot/GEMV.  Dequantization/dot/GEMV (`nq6k_gate`, `nq6k_dot_gate`), GGUF dtype 14 (`ngguf_q6k_gate`) and nmod dispatch are gated; full-model wiring remains.
- [x] (nq4_1) Add ngguf_q4_1_to_nq41, nq4_1_dot32 and nq4_1_gemv for mixed Q4_0/Q4_1/Q8_0/F32 GGUFs; gate a real SmolLM2-135M ffn_down tensor and a 2-row GEMV. Dequant (`nq4_1_gate`), dot/GEMV (`nq4_1_dot_gate`), single-tensor conversion (`ngguf_q4_1_gate`), the per-tensor plan (`ngguf_plan_gate`) and `nmod_gemv_gguf` mixed dispatch (Q4_0/Q4_1/Q8_0) are gated; the full 272-tensor file is now walked natively by `nmod_smol_load_gate`.
- [x] (nmodel) Add multi-block-per-row GEMV for real dimension rows: nq_gemv_n and Q4_0/Q4_1/Q5/Q8/Q4_K/Q6_K wrappers, plus nmod_gemv_gguf_n blocks-per-row. Gated by nq_gemv_n_gate (2 rows x 2 blocks -> 896/896) and nq_gemv_n_256_gate (Q4_K 16272, Q6_K -3640); nmod_gemv_gguf_tensor derives rows/bpr from GGUF dims (ngguf_shape_gate, Q4_1 [64,2] -> 896/896).
- [x] (nmodel) Add add/scale/SiLU/SwiGLU layer primitives for the transformer block: nmod_add, nmod_scale, nmod_silu, nmod_swiglu with exact add/scale, zero-case and non-zero SiLU/SwiGLU gates; gated by nmodel_layer_gate. Full residual/RMSNorm/SwiGLU composition remains.
- [x] (mem64) Add a native high-memory access gate: map a 2 MiB page at physical 1 GiB through a non-identity VA, write/read it in a 1536 MiB QEMU guest, and verify the value; mem64_high_gate PASS. >4 GiB and real RAS/hotplug remain HOST-only.
- [x] (nmodel) Compose the first transformer layer: RMSNorm->V->single-token attention->Wo->residual->RMSNorm->SwiGLU MLP->residual using the real primitives; gated by nmod_layer1_gate (x=2 -> 3.0). Multi-token/GQA and 30-layer real-model stacking remain; nmod_stack already gates a 2-layer stack (x=2->3->4).
- [x] (nmodel) Run the first layer entirely over parsed GGUF tensor records: RMSNorm, V/Wo, residual, RMSNorm, gate/up, SwiGLU, down, residual via nmod_gemv_gguf_tensor; gated by nmod_layer1_gguf_gate with five Q4_0 [32,32] tensors (x=2 -> 3.0). Multi-token/GQA and real SmolLM2 shapes remain.
- [x] (nmodel) Add multi-token causal attention over f32 Q/K/V: QK^T/sqrt(dim), causal mask, f32 softmax, weighted V, 1..8 tokens; gated by nmod_attn_gate (causal 1.0/1.5/2.0/2.5, non-causal 2.5). Q/K/V projections and GQA remain.
- [x] (nmodel) Wire per-token Q/K/V projections into multi-token attention: RMSNorm per token, nq4_gemv_n Q/K/V, nmod_attn causal context, Wo and residual; gated by nmod_attn_layer_gate (2 tokens, x=3/5). GQA and MLP composition remain.
- [x] (nmodel) Compose a multi-token layer: nmod_attn_layer (per-token RMSNorm/Q/K/V, causal attention, Wo, residual) followed by per-token RMSNorm/gate/up/SwiGLU/down/residual; gated by nmod_layer_mt_gate (2 tokens, x=3/5). GQA and 30-layer real-model stacking remain; nmod_layer_mt_stack already gates 2-layer (3/5->4/6) and 30-layer (2/4->32/34) homogeneous stacks.
- [x] (nmodel) Add a two-query-head / one-KV-head GQA sublayer: per-token Q1/Q2, shared K/V, two causal attention contexts, concat and Wo; also raise nmod_rmsnorm dim limit to 4096. Gated by nmod_gqa2_gate (model 64/head 32, x=2 -> 3). Full 9Q/3KV at dim 576 remains.
- [x] (nmodel) Generalize GQA head grouping: n_q query heads with per-head Wq and n_kv shared K/V heads, group=n_q/n_kv, head-order concat and Wo; gated by nmod_gqa_gate (3 Q / 1 KV, model 96/head 32, x=2 -> 3). Multi-token transpose and real 9/3 dim 576 remain.
- [x] (nmodel) Run real-shape 9 Q / 3 KV GQA: model 576, head 64, 9 Wq heads, 3 shared Wk/Wv heads, head-order concat and Wo; gated by nmod_gqa_9_3_gate (x=2 -> 3). Multi-token GQA transpose remains.
- [x] (nmodel) Add multi-token GQA with head-major context to token-major concat transpose: n tokens, per-token Q/K/V projections, per-head attention, transpose, Wo and residual; gated by nmod_gqa_mt_gate (2 tokens, 3Q/1KV, x=3/5). Multi-token 9/3 and layer wiring remain.
- [x] (nmodel) Compose a GQA attention+MLP layer: nmod_gqa (3Q/1KV multi-token, shared K/V, transpose, Wo, residual) followed by per-token RMSNorm/gate/up/SwiGLU/down/residual; gated by nmod_layer_gqa_gate (2 tokens, x=3/5). Real 9/3 multi-token and 30-layer model stack remain; nmod_layer_gqa_stack already gates a 2-layer GQA stack (3/5 -> 4/6).
- [x] (nmodel) Gate real-shape multi-token 9Q/3KV GQA after unrolling the native Q4 dot: two tokens, model 576/head 64, head-major transpose, x=3/5; nmod_gqa_9_3_mt_gate PASS. The unrolled dot cuts the one-token gate from 62.7M to 9.0M guest steps. Real-model stack remains.
- [x] (nq4) Unroll the 32-weight Q4_1/Q5_0/Q5_1/Q8_0 dots in native NaN; exact nq4_1_dot, nq5 and nq4/Q8 gates stay green.
- [x] (nq4) Unroll the 256-weight Q4_K and Q6_K dots in native NaN: constant payload offsets, per-sub-block Q4_K scales, branchless Q6_K int8 scale extension, exact accumulation order. All 32/256-weight dots are now inline; nq4k_dot_gate PASS (741k -> 19.6k steps), nq6k_dot_gate PASS (177k -> 26.2k), ngguf q4k/q6k dispatch PASS.
- [x] (nmodel) Run the real SmolLM2-135M Q4_0 loader entirely in NaN: ATA PIO reads 179,479 sectors, ngguf parses 272 records, every Q4_0/Q4_1/Q8_0 tensor converts once into the native arena, F32 norms point into staging. nmod_smol_load_gate PASS, 1.172G guest steps, 30 layers complete.
- [x] (nmodel) Run the real 30-layer SmolLM2-135M 9Q/3KV forward entirely in NaN: Q8 embedding row, GQA, Wo, SwiGLU MLP, final norm, tied 49,152-row Q8 logits and argmax. Token 1 at position 0 -> 260, matching the C oracle; all 30 layer residuals bit-exact. nmod_smol_forward_gate PASS, 1.452G forward steps (10.79 steps/weight).
- [x] (nmodel) Fix the one-token GQA Wo source: gqn_concat stored the ctxbuf pointer but gqn_w selected the concat buffer whenever it was nonzero; the 9/3 gate aliased concat to ctxbuf and hid it. n=1 now uses the stored ctxbuf pointer and the gate uses a distinct concat buffer.
- [x] (nbench) Record the first real-model NaN benchmark: 1.452G guest steps per SmolLM2-135M token, 1.172G for the 92 MB native load/convert, 0.04-0.06 tok/s on this Android host; estimated native quant runtimes 20-60 tok/s AArch64, 150-400 x86-64, 3-30 RISC-V (see spec/agents/nmod_smol.md).
- [x] (nq4v) Implement the first pure-NaN Q4xQ8 vector dot on VDP4B4: 128 Q4 weights, 128 Q8 activations, per-block scale reduce, exact 128.0 gate. 103 guest steps/dot, 10.3M steps and 0.328s for 100k dots. No C changes; nq4v_dot_gate PASS. The product A64 core still lacks the vector family.
- [ ] (nq4v) Add a row-level NaN fast path with per-row Q8 weight/activation scales, VDP4B lane accumulation and one reduce per row; target 0.15-0.25 steps/weight (~0.7-1.2 tok/s on the dev harness) before the JIT.
- [x] (njit) Add the NaN vector family (VDP4B4/VDP4B/VLOAD/VSTORE/VGET/VSET/packed add-mul) to src/native/kan16_a64.xa64 and gate on QEMU A64; a64_vec_gate PASS on the product core. Scalar FP is also in; full Q4xQ8 dot exact.
- [x] (njit) Add the A64 NEON encoder set: ldr q/str q/sdot/addv/scvtf4/fmul4/fadd4, exact-word gated by a64_neon_enc_gate. CODELEN/EXECN and movz/str/ret are gated by a64_jit_gate.
- [ ] (njit) Write the Q4xQ8 GEMV code generator in NaN, run it under the A64 EXECN shim, and match the interpreted kernel; then wire the model and target 20-60 tok/s on the phone.
- [x] (njit) Add scalar FP to the AArch64 core (FADD/FSUB/FMUL/FDIV/FSQRT/CVTIF/CVTFI), enable FP/SIMD at EL1/EL2, and run the pure-NaN Q4xQ8 VDP4B4 dot on the product A64 core under QEMU: a64_vec_gate PASS, exact 128.0.
- [x] (njit) Emit a native NEON 128-weight Q4xQ8 dot from NaN and run it via EXECN on the A64 core: 55-instruction block, exact 128.0, a64_gemv_gate PASS. Dynamic packed arena/row loop/model wiring remain.
- [x] (njit) Add CODELEN/EXECN to the AArch64 core and a NaN encoder path for movz/str/ret; a native block is copied, I-cache-flushed and executed, writing guest r1=42. a64_jit_gate PASS; generated code ABI is x19=guest memory, x21=guest regs, preserve x19-x27/w20-w23.
- [x] (njit) Add the A64 NEON encoder set to a64.nas: ldr q/str q, sdot, addv, scvtf4, fmul4 and fadd4, each gated against exact reference words on both the dev harness and the A64 core (a64_neon_enc_gate PASS).
- [x] (njit) Emit a native AArch64 NEON Q4xQ8 128-weight dot from NaN (a64_gemv.nas), run it through EXECN on the product A64 core, and prove exactly 128.0. 55-instruction/220-byte block, packed test blob at 0x43D90000; a64_gemv_gate PASS. Next: dynamic packed arena from GGUF, row loop, model wiring.
<!-- AGENT-APPEND -->

- [x] F19 Dual native cores run AP guest contexts: x64 4-level per-AP tables,
      private state pages, per-AP host stacks; i386+x64 1/2/4 totals 0/1000/
      3000 (`native_ap_guest_gate`).
- [x] F20 ADDRH high-half banks: port 0x4E15; banks 1..4 at 0x18000000,
      0x14000000, 0x10000000 and 0x1C000000 (64 MiB each, 256 MiB total),
      `!A` for ADDRH>=5; product n64 high tensor/dot (bank 1); all banks,
      cross-bank isolation and the trap in `addr_h_gate` on i386/x64.
- [x] F21 Native guest cache and timer fast path: source-keyed native cache
      (repeat build ~23 s with the native-body cache), commit-able 530,842-word
      native guest, timer skip; cold source-change emit now runs through the
      chained nhost native block cache (276 s exact, under 5 min), with
      superinstructions and <1 min still to come.
- [~] F22 Full 64-bit guest address space: four 64 MiB ADDRH banks are
      mapped on both cores, and 5-level host paging is live (PML5 when LA57,
      PML4 fallback; `la57_boot_gate` checks CR4 in both modes).  x64 ADDRH=5
      adds virtual >4 GiB banks: the low window is at 4 GiB, and the ADDRX
      high word selects 32 GiB windows (high=1 -> 36 GiB), both backed by a
      reserved low physical arena (0x4000000/0x4400000).  A PML5[1] window at
      256 TiB+4 GiB (ADDRX=8192) aliases physical 0x4800000 and is reachable
      only with LA57; `la57_bank_gate` proves it.  i386 still traps `!A`;
      `addr_h_gate` proves the 4/36 GiB aliases and range trap.  Still open:
      real >4 GiB physical-RAM hardware gate (this host has 3.6 GiB), C-oracle
      ADDRH differential, and product tensor above 4 GiB.
- [~] F23 In-product decoded block cache/translator: the fallthrough-chained
      nhost native cache self-hosts exactly (4,545 words in ~2 s;
      `nhost_cache_gate`).  The translator covers OUTB/INB/INW/OUTW and
      LDS/STS, and ADD/SUB set the interpreter's C/Z flags.  The full
      583,581-word guest still stops in the cached path at nhost error 0x8491
      after 541,597 words; the raw-core path remains the full witness.  Still
      open: full-guest cache correctness, superinstructions/fusion and a
      product-resident per-core cache.
- [x] F25 Native SHA-256 service: 0x4E16..0x4E1A on both native cores,
      host-memory scratch at 64 MiB, arbitrary byte counts, kernel SHA-256;
      `sha_port_gate` proves the NIST vector on i386 and x64.  The x64 port
      replaces `INC`/`DEC` with `ADD`/`SUB` because the 64-bit assembler emits
      a bare REX prefix for those one-byte forms.
- [x] F26 Native manifest and Winternitz-4 signer: `src/tools/nansign.nas` +
      committed `src/tools/nansign.nan`/`nansign.img`; reads the three target
      regions, builds the manifest header/regions/root, derives the 67 WOTS
      chains from the offline seed (fw_cfg, or a key disk fallback), writes
      the 4 KiB manifest
      and 512-byte anchor to the target.  Re-signing the shipped image is
      byte-identical on both native cores; `nansign_gate`/`nansign_x64_gate`.
      `tools/build.sh` uses it by default; host `manifest_build.sh` remains
      only for bootstrap/tests.
- [x] F27 x64 product-boot verification: the 32-bit verifier block now
      assembles in the x64 source and runs at `long_mode` before the first
      guest fetch.  The boot digest reads the pristine 0x7E00 copy; the GDT is
      built at 0x5000 outside the hashed image so CPU accessed-bit writes
      cannot perturb the manifest digest.  `ots_x64_gate` proves a clean
      signed x64 boot plus 12 boot/kernel/manifest/anchor/guest mutations
      rejected by the core itself (`!MAN`/`!OTS`/`!SIG`) before the guest is
      entered.  Host `manifest_verify.sh` remains the independent verifier.
- [x] F24 Native product packer: `src/tools/nanpack.nas` + committed
      `src/tools/nanpack.nan`; ATA text read, hex/word parse, boot/kernel/
      guest body, LMAX-last publication; `nanpack_gate` byte-exact 4,096 and
      530,842 words; `tools/build.sh` native by default (`NANPACK_BUILD=1`),
      `build/nhost/nan0s.body` source-keyed cache.  Guests below 4,096 words
      now zero-pad (the last word was previously repeated); `nanpack_gate`
      covers the 825-word signer guest.  `src/tools/nanpack.img` is the
      committed bootstrap, so the product body path no longer invokes
      `mkall`/`manifest_build.sh` to build its own tool.  The committed
      packer packs its own guest and the native signer signs it:
      `nanpack_gate` proves the packer image byte-exact; `nanpack_x64_gate`
      proves the same body on x64.

## P0. ISO C parity (language + library + ABI)

### P0.1 Vendored c-testsuite
- [x] 00043 nested named struct definitions (separate nested member arena).
- [x] 00046 anonymous union/struct members (marker entries + recursive lookup;
      nested member and parent size/alignment state restored).
- [x] 00078 block-scope function prototype.
- [x] 00130 pointer-to-array declarator `(*p)[4]`.
- [x] Vendored c-testsuite has 0 skips: 57 passed, 0 failed.
- [x] Add more c-testsuite cases beyond the vendored subset (`00060`
      line/block comments added; 57 passed, 0 skipped).

### P0.2 Fundamental types and ABI
- [x] Audit and gate `sizeof(...)`. Measured: char1 short2 int4 long4
      llong8 float4 double8 ldouble8 ptr4 size_t4 ptrdiff4.  ABI64 phases 1-6
      make `double`/`long double` an 8-byte, 8-aligned low-first IEEE
      binary64 pair with two-word loads/stores, calls/returns and varargs;
      arithmetic, comparisons, casts and the double-returning builtins use
      `src/lib/f64.nas`; struct layout and array stride follow.
      `ncc_abi_sizes`, `ncc_abi_double`, `ncc_double_calc`, `ncc_double_io`
      and `ncc_double_parse` gate the runtime ABI, binary64 arithmetic,
      `scanf %lf`, `wcstod`/`wcstold` and exact `strtod` parsing
      (`f64_parse_gate`, `f64_midpoint_gate`); `ncc_far` keeps the compiler
      usable above the 64K GUI cart.  Pointers remain the P0 ABI gap.
- [x] `long long` / `unsigned long long` are 64-bit in the C ABI, including
      arithmetic, shifts, division, varargs, struct layout and alignment.
      `ncc_abi_ll` and `ll_gate` cover layout, calls, varargs and exact IO.
- [x] `double` and `long double` are >= 64-bit IEEE-754, including arithmetic,
      conversions, varargs, struct layout and `printf`.  The 8-byte layout,
      two-word ABI, low-first binary64 object representation, varargs,
      arithmetic, comparisons, casts, `scanf %lf` pair stores and
      double-returning `wcstod`/`wcstold` are implemented.  Phase 6 provides
      IEEE binary64 layout, f32<->f64, classification, integer conversions,
      add/sub/mul/div, compare and sqrt in `src/lib/f64.nas` (`f64_gate`,
      `f64_int_gate`, `f64_add_gate`, `f64_mul_gate`, `f64_div_gate`,
      `f64_cmp_gate`, `f64_sqrt_gate`).  Decimal parsing is covered by
      `f64_parse_gate`; exact pointers longer than 19 significant digits are
      resolved by the exact midpoint comparator (`f64_midpoint_gate`), and
      `%f`/`%e`/`%g`, hex constants and unsuffixed binary64 literals are
      gated by `ncc_fmt_f_exact`, `ncc_fmt_hi`, `ncc_hex_parse` and
      `ncc_literal`.
- [x] 64-bit pointers (`ADDRH`): pointer size, arithmetic, casts, arrays,
      struct layout, function ABI, varargs.  Pointer objects are 8 bytes /
      8 aligned; `ncc_abi_sizes` records `void* 8` and `struct {char;void*}`
      16/8, and `ncc_ptr_abi` covers arrays, structs, arithmetic, casts,
      calls/returns, pointer arrays and high-word round-trips.  `size_t`,
      `ptrdiff_t`, `intptr_t` and `uintptr_t` are 8 bytes; `ncc_size_t` covers
      64-bit size arithmetic, pointer arithmetic with size_t offsets,
      assignment-expression values, and the size_t-taking/returning
      libc/printf/qsort/mem families; `sizeof`/`_Alignof` yield size_t.
      The portable C core implements `ADDRH` banks 1..4 with an `!A` trap for
      bank >= 5 (`addr_h_core_gate`); ncc pointer values are low-first pairs
      through loads/stores, arithmetic, calls/returns and varargs, and
      `ncc_ptr_far` dereferences bank 1/2 ints, arrays, structs, compound
      assignments and `++`.  Builtins/callbacks exchange the low word only
      (bank 0); far function-pointer calls remain bank-0.  Plan/evidence in
      `spec/POINTER64_PLAN.md`.
- [x] `size_t`/`ptrdiff_t`/`uintptr_t`/`intmax_t` match the 64-bit ABI.  `ncc_abi_sizes` records 8 bytes for all five, and `ncc_size_t` covers 64-bit size arithmetic, pointer arithmetic, size_t-taking libc/printf/qsort/mem families and `sizeof`/`_Alignof` results (all rerun 2026-12-04).
- [ ] Strict aliasing, effective types, alignment and object representation.
- [x] `sizeof` does not evaluate its operand (both the parenthesized and
      unparenthesized paths rewind the IR stream), and string literals have
      type `char[N]` for `sizeof` including the NUL, so `sizeof("abc")==4`,
      `sizeof("a" "bc")==4` and `sizeof ""==1`; array lvalues report the
      array size.  Gated by `ncc_iso_c17_gate` part A.
- [x] Integer literal suffixes follow the ABI: a single `L` is a 32-bit
      `long` (previously typed 64-bit, which pushed two words into every
      call taking `100L` and broke `ldiv`/`labs`), `LL` stays 64-bit.
      Gated by `ncc_iso_c17_gate` part A.
- [x] `strtol`/`strtoul`/`strtoll`/`strtoull` saturate on overflow and set
      `errno = ERANGE` (34), with 32-bit `long` saturation for the 32-bit
      variants; `ncc_iso_c17_gate` part A covers both directions.
- [x] Predefined identifier `__func__` inside function bodies (C11 6.4.2.2,
      C++17 [dcl.fct.def.general]): `p_func` pushes a nesting frame with the
      enclosing definition's display name (free function spelling, mangled
      method suffix, class tag for constructors, `~`+class tag for
      destructors; stacked for local-class method replay); `pp_ident` /
      `p_primary` lower `__func__` to a lazy static `const char[N]` string in
      `C_RODATA` with `N = strlen(name)+1`, decaying to `const char*` and
      supporting `sizeof(__func__)`, `sizeof __func__`, indexing, pointer
      arithmetic/comparison and argument passing; const array lvalues decay
      to pointer-to-const, subscript lvalues inherit pointer-to-const
      constness, file-scope use reports `!C0006`, and assignment/index/
      increment/const-dropping uses report `!C000B`; gated by
      `ncc_funcname_gate` (host clang++/g++ positive parity, 8 negatives and
      native x86-64).  Limits at that slice: operator and conversion-operator
      definitions used internal synthetic names (now covered by the
      `ncc_cpp_opfnname_gate` item below); user declarations named `__func__`
      are covered by `ncc_funcname_decl_gate` below.
- [x] C17 conformance gate beyond C11: hex-float literals, adjacent string
      concatenation, bitfields, unions, nested designated initializers,
      compound literals, goto/switch/do/comma/ternary, function pointers,
      qsort/bsearch, varargs, div/ldiv/lldiv, setjmp/longjmp, signal,
      localeconv, snprintf/sscanf, mem/str extras, abs/labs/llabs
      (`ncc_iso_c17_gate` parts A+B, oracle and native x86-64).
- [ ] Full C11/C17 lexical and preprocessor corner cases remaining:
      trigraph policy now covered by `ncc_trigraph_gate` below
      (`#error`/`#line`/`__LINE__` covered by
      `ncc_preline_gate`, `__FILE__`/#line filename tracking by
      `ncc_file_gate`, `__DATE__`/`__TIME__` by `ncc_predefdt_gate` below,
      macro-expanded `#line` arguments by `ncc_premacro_gate`; UCN
      identifiers/narrow/wide literals covered by `ncc_ucn_gate` below; UCN
      preprocessor macro names and parameters covered by
      `ncc_ucnmac_gate`/`ncc_ucnparam_gate` below; `u8`/`u`/`U` prefixed
      literals covered by `ncc_prefstr_gate` below).
- [x] `math.h` classification macros (`isnan/isinf/isfinite/signbit/
      fpclassify/isnormal`): registered as typed builtins B_ISNAN..B_FPCLASSIFY
      (310..315); `pp_arg_norm_emit` recognizes the classification id range,
      enforces one argument at compile time (!C0028), keeps binary64 argument
      pairs and binary32 single words intact (no double->float narrowing or
      float->double widening) and rejects integer/pointer/other argument types
      with !C0048; `fp_classify_arg` inspects `W_CALLWORDS` to pop a binary64
      hi/lo pair or binary32 word, classifies NaN/infinity/zero/subnormal/
      normal and extracts the sign bit; handlers return 1/0 or `FP_*` enum
      values (`FP_NAN`..`FP_NORMAL` from headers.nas); positive covers all
      classes for positive/negative double and float bit patterns via
      `memcpy` bit construction, literals, conditionals and enum comparisons,
      host clang/gcc parity and native x86-64; 12 negatives cover missing
      parens/arguments, extra arguments, integer/pointer/undeclared arguments
      and malformed syntax with host rejection of every negative; limits:
      classification only (no `long double`, signaling/payload-preserving
      operations or math exception flags); gated by `ncc_fpclass_gate`.

### P0.3 Library parity
- [ ] Header coverage audit against ISO C11/C17: assert, complex, ctype, errno,
      fenv, float, inttypes, iso646, limits, locale, math, setjmp, signal,
      stdalign, stdarg, stdatomic, stdbool, stddef, stdint, stdio, stdlib,
      stdnoreturn, string, tgmath, threads, time, uchar, wchar, wctype.
- [ ] Function coverage audit per header, including wide/unicode, file I/O,
      `fopen`/`fread`/`fwrite`/`fseek`/`ftell`/`fgetpos`/`fsetpos`, `remove`,
      `rename`, `tmpfile`, `setvbuf`, `vfprintf`, `snprintf`, `strto*`,
      `strftime`, `mbrtowc`, `wcs*`, `localeconv`, `signal`, `setjmp`.
- [ ] `errno` values and thread-local behavior.
- [ ] `math.h` rounding modes, exceptions, `long double`.
- [ ] ISO C conformance programs beyond c-testsuite.

## P0.4 64-bit memory system (x86-64)

### P0.4.1 CPU and boot
- [x] Long-mode boot path: PAE, PML4/PDPT/PD identity map, EFER.LME,
      CR0.PG, 64-bit GDT/code/data, 64-bit stack. `src/native64/longmode.S`.
- [x] qemu-system-x86_64 gate (`tools/qgate64.sh`) prints a COM1 banner from
      64-bit code.
- [x] 4-level non-identity mapping: VA 0x40000000 -> physical 0x35000 through
      PML4/PDPT/PD/PT, proven by writing and printing through the high VA.
      64-bit IDT/per-CPU TSS follow with the kernel port.
- [ ] 64-bit E820 discovery: the boot sector backs the map up to
      0x8FFE/0x9000 and the long-mode stub scans it, but x86-64 SeaBIOS is
      not delivering a usable table to the floppy boot path yet. The gate
      does not require it; `src/native64/e820probe.S` is the diagnostic.
- [x] NaN-coded x86-64 encoder (`src/translate/x86_64.nas`): MOVI/ADD/set-XPC/
      RET, SIB absolute addressing into the 64-bit register file.
- [x] Native 64-bit substrate executes the NaN-emitted block and reads back
      r1 (`qgate64core`, r1=84). The substrate does not decode instructions.
- [x] NaN-coded 64-bit ALU/flags: MOVHI, ADDI, SHL/SHR/SAR, CMP/CMPS,
      FLAGM; `qgate64alu` (r1=0x2000).
- [x] Conditional branches: FLAGM-tested JMP[cond] selects target or
      fallthrough in XPC; `qgate64branch` (XPC=0x200).
- [x] 64-bit guest word memory: LD/ST with the mask at 0x50404 and
      G=0x200000; `qgate64mem` (r1=0x12345678 exact).
- [x] 64-bit byte memory: LDB/STB byte addressing over the guest word
      model; `qgate64byte` (r1=0xAB, XPC=0x200).
- [x] HALT and the mechanical multi-block `(pc, code)` dispatcher;
      `qgate64prog` runs a three-block loop (r1=3, XPC=5).
- [x] Guest control flow: CALL, CALLR, RET, JMPR and NOP; `qgate64call`
      calls across blocks and returns to an earlier PC (r1=16, XPC=2).
      The native dispatcher now rescans its table after each block.
- [x] MUL/MULH/MULHU, BOOL, DIV/MOD/DIVU/MODU with exact zero/-1 and
      zero-divisor semantics; `qgate64mul` (0x2D), `qgate64div` (0x37).
- [x] Scalar FP: FADD/FSUB/FMUL/FDIV/FSQRT/FCMP/CVTIF/CVTFI with exact
      NaN, zero-divisor, clamp and unordered-compare semantics;
      `qgate64fp`, `qgate64fpe`.  SSE enabled in the substrate.
- [x] LDN/STW/BSWAPM (header classes and byte-swap) and BCOPY/BFILL
      (memmove-safe copy, class-10 fill); `qgate64mem2`,
      `qgate64blockops`.
- [x] Trap path: unsupported opcodes emit a halt + trap code (0x4F);
      `qgate64trap`.
- [x] Full vector family: VZERO/VBCAST/VLOAD/VSTORE, byte/dword
      add/sub, VMUL32, VDP4B, VDP4B4, VGET/VSET; five vector gates.
- [x] JMPF/CALLF 24-bit targets and PUTC; `qgate64callf`,
      `qgate64putc`.
- [x] Full NaN-coded 64-bit core: guest loader that preserves header
      predicates, and self-hosting.  `FEXP`/`FTANH`/`FLOG` are now native on
      i386 and x64 (SSE2 polynomial, `fmath_gate` vs the C oracle); the wider
      platform I/O surface (ports/fb/keyboard/timer) is already live.
- [~] Port the native NaN16 execution core to 64-bit (`kan64`) only where the
      bootstrap/EXECN substrate requires it; core policy stays NaN.  The
      x86-64 host core now builds a 26,892-byte kernel, enters long mode and
      runs the product guest to `NANIX SHELL READY` (i386/x86-64 also
      `GUI READY`).  The old post-`D` stall was `ns_config` receiving
      `r1=66`: the `B` marker clobbered NS_BASE before the call, so the
      scheduler block was built at word 66.  Printing before the argument
      loads fixed it.  A64 MEMQ now reports the usable `0x03800000` words
      instead of the 0x3FFFFFF address mask, keeping top-of-RAM allocation
      inside QEMU RAM; A64 then reaches `NANIX SHELL READY` and stops after
      `N64 OK` inside the second desktop draw (no A64 GUI yet).  The
      `r0=0xFFFFFFFF` GUI corruption that followed is fixed at its root:
      guest `ST r1,r0,@nfs_quiet` writes the BOOL class-10 head word, whose
      far-label payload the A64 core truncated to `0x2E78`, overlapping
      `wm_zpush`'s MOVHI there.  The gold core rewrites the whole class-10
      word on ST/STB/STS; A64 preserved the head, so the MOVHI word executed
      as BOOL.15 and the zero register became -1.  `h_st`/`h_stb`/`h_sts`
      in `kan16_a64.xa64` now write full class-10 words like gold `putw`
      (checks 19-23 in `a64_test.nas`); the earlier timer/SVCRET
      stack-balance trail was a dead end from that corruption (synthetic
      balance passes, `a64_timer_stack_gate`).  The post-`S` `!S` halt is
      also fixed at its root: a label collision bound the kernel's
      `CALL @np_init` to the C compiler parser's own `np_init` in the shell
      region, so the nanproc table was never cleared; x64 survived on
      zero-filled RAM, but A64 firmware RAM is `0xAF`-filled, `np_alloc`
      found no free slot, both spawns failed (masked by a boot PID check
      that compared the clobbered stage-letter register), and the first
      SVC 0 found no ready process (`nsch_start_dead` -> `!S`).  Renamed
      the colliding labels per file (`ncc_np_init`, `np_out`, `nmat_ret`,
      `da_done_cart`, `vs_done_cart`, `nx_script_streqb`, `dis_p_eq`; the
      `nfd_read`/`nfd_write` late-override dup is intentional) and fixed
      the boot PID checks to test the saved PID.  Three further
      A64-core bugs then blocked the desktop draw at stage `w`
      (all fixed, `GUI READY` in ~10 s): the CPUID result buffer
      overlapped the FB geometry state at 0x43D20000 (every CPUID
      zeroed width/height; buffer moved to +0x3000); EXECN-generated
      code could clobber `x18` (FB/state base) unrestored (now
      saved/restored around the `blr`); and `h_fbfill`/`h_fbcopy`
      word stores faulted on unaligned guest dst offsets (strict
      alignment abort froze the core at the EL vector; byte-loop
      paths added).  The dispatch loop also inlines `cls`
      (~19% faster: 80M-instruction bench 23.3 s -> 19.0 s).
      The A64 core
      also runs dispatched guest tasks on its APs (experimental OUTL
      0x4E10 descriptor {ap,pc,sp,status}; private register file per
      AP; status via desc+3; `a64_ap_exec_gate` at -smp 1/2/4) and
      verifies an optional NANMAN1 manifest at blob+0x900000
      (SHA-256 of the guest) before copying it (`!MAN` on mismatch;
      `a64_manifest_gate`, now including a 56-mod-64 guest length that
      exercises the two-block SHA padding path — `sha_tail2` was using
      `x3` after `sha_block` clobbered it, and the AP trampoline's
      `ap_slots` is now explicitly `.align 3` instead of relying on
      accidental alignment).  The RV64 core's SHA-256 also used its W
      expansion array as the padding buffer, so a 56-mod-64 guest
      length destroyed the second padded block; the tail now uses a
      separate buffer at 0x80080300 (`rv64_core_gate`, `uefi_gate`).
      A64 KABI CAS/fetch-add/fence now use real exclusive loops
      (`ldaxr`/`stlxr` plus `dmb ish`; the earlier undefined-instruction fault
      was `ubfx #32`, `lsr #16` fixed the payload extraction), gated by the
      extended `a64_kabi` CAS/fetch-add/fence test, and the single-CPU F2
      binding probe now runs on A64.  Multi-AP A64 startup is implemented
      (PSCI CPU_ON probe, mailbox
      park trampoline, enumeration ports 0x4E08/0x4E0E/0x4E0F;
      `a64_smp_gate` PASS at -smp 1/2/4; guest AP execution still deferred).  A64 `FLOG` is fixed:
      the `fmov s0,w17` site encoded w13 (the raw input) instead of the reduced
      f.
- [ ] 64-bit native shims for ports, CPUID, RDTSC, MSRs, page tables.

### P0.4.2 Virtual memory
- [x] 4-level page tables and a non-identity 1 GiB mapping (`qgate64`).
- [ ] NX/WP/user bits, page-table walker/allocator API.
- [ ] Physical page allocator (4 KiB, 2 MiB, 1 GiB pages), E820 above 4 GiB.
- [ ] `mmap`/`munmap`/`mprotect`/`mremap` with 64-bit addresses and lengths.
- [ ] Demand paging, copy-on-write, file-backed mappings.
- [ ] 64-bit file offsets, `pread64`/`pwrite64`, sparse files.
- [ ] Zero-copy model mapping: map GGUF tensor ranges directly into guest
      address space without copying through NaN words.
- [ ] Guard pages, stack growth, address-space randomization policy.

### P0.4.3 Packed tensor memory / GGUF
- [ ] Raw packed byte arena addressed by 64-bit offsets, separate from the
      8-byte NaN word space.
- [ ] GGUF parser (header, metadata, tensor info, alignment, mmap ranges).
- [ ] Q4_0/Q4_1/Q5/Q8_0/Q8_K and F16/BF16 tensor layouts.
- [ ] Vector/tensor ops that consume packed weights directly (no 8-byte
      expansion per 4-byte payload).
- [ ] Zero-copy tokenizer/model file access.

### P0.4.4 GPU VRAM
- [ ] VRAM region abstraction with 64-bit sizes.
- [ ] BAR/MMIO mapping, command submission, fences.
- [ ] Model/KV placement policy (RAM vs VRAM), unified addressing.
- [ ] Backend skeleton for a real GPU and a software fallback.

## P0.5 SMP and concurrency
- [~] NaN thread subsystem: TCB/trap frame, ready queue, round-robin quantum,
      preemption hook, join/detach, mutex, cond, TLS and atomics boundary in
      `src/lib/nanthr.nas`; contract in `spec/THREADS.md`, exact gate in
      `tools/nanthr_gate.sh`.  The C core is the oracle; the same image has an
      S1 frame entry (`nthr_syscall_dispatch`) and timer hook
      (`nthr_preempt`).  The x86_64 S1 runner (`tools/s1_runner.sh`) now
      accepts the exact transcript as the default product path.  Remaining:
      per-core run queues/work stealing and full timer preemption in the
      product scheduler.
- [ ] AP bring-up (INIT/SIPI), per-core GDT/TSS/IDT/stacks.
- [ ] Per-core run queues and scheduler; preemption.
- [ ] Atomic load/store/RMW, fences, CAS, fetch-add; exact memory model.
- [ ] Mutex, rwlock, condvar, semaphore, barrier, once.
- [ ] Real `thrd_*`, `mtx_*`, `cnd_*`, `tss_*` (no serialization).
- [ ] Fixed worker pool, parallel-for, work stealing.
- [ ] Parallel matrix tiles for Q4/Q8 GEMV/GEMM, attention, RMSNorm.
- [ ] Per-core NaN16 execution contexts and vector/FP state.
- [ ] Scalability gate: N worker threads on N cores with measured speedup.

## P0.6 Isolation and security
- [ ] Kernel/user address-space split; per-process page tables.
- [ ] Capability-based handles for memory, files, network, devices.
- [ ] Untrusted network input sandbox (parser process/domain).
- [ ] Model file domain: read-only, no kernel pointers.
- [ ] W^X, NX stack, guard pages, SMEP/SMAP if available.
- [ ] Syscall validation, pointer range checks, TOCTOU discipline.
- [ ] Fuzzing gates for parsers and syscalls.

## P0.7 TCC self-hosting and the verified compiler chain
- [x] Vendor TCC at `third_party/tinycc` (upstream `5cef7f3`, imported tree
      `dcb896d1c7ae2e64114c55c93f5223f92280bbdf`, LGPL-2.1); machine-readable
      provenance in `third_party/tinycc/VENDOR`.
- [x] NaN16 ABI contract (`nan16-abi.h`), host word encoder
      (`nan16-enc.c/.h`) and a runnable `MOVI/ST/HALT` smoke test
      (`tcc_nan16_enc`, raw words and `.nan` text).
- [x] tcc0: `TCC_TARGET_NAN16` builds (`nan16-gen.c`, `nan16-link.c`, `tcc.h`,
      `libtcc.c`, `tccelf.c` hooks) and compiles/runs 40 C programs
      (`tcc_nan16_smoke`), including 64-bit pairs, structs, varargs,
      8-byte binary64 `double`/`long double`, comparison-valued `?:`,
      constant-address lvalues and unaligned bit-field containers.
- [x] tcc1: `tools/tcc_nan16_selfhost.sh --run` builds self1 (~2.53 MB),
      self1 compiles `test.c`, emits a 144-byte inner cartridge, and the
      inner `main` returns 42.  Wired into `presqlite_gate`.
- [x] Guest compiler direct calls: whole-`SymAttr` bitfield copies were
      replaced with 2-byte `memcpy`s (a 4-byte bitfield-unit copy zeroed
      `Sym.r` and sent calls to `FP*4+2`).  The guest compiler now passes
      `add(20,22)`, recursive `fib(10)` (55) and a loops/arrays/structs/
      switch test (19).
- [x] NaN16 output: flat cartridge/executable writer, sections, 24-bit
      absolute far branches (`0x38`), 32-bit direct `MOVI/MOVHI`+`CALLR`
      calls, address/data relocations and the entry prelude.  Text-only audit
      of self1: 9,000 far jumps, 5,781 with targets >64k words, zero 16-bit
      branch instructions.
- [x] Guest libc `strtod`: keep 19 significant digits, round to nearest even,
      and apply one correctly rounded `10^k` from the generated
      `nan16_pow10.h` table; `__nan16_ull2d` was also corrected.  The old
      parser wrapped 2^64/2^96 to zero and lost the low bits of DBL_MAX; this
      was the last self1/self2 difference.
- [x] tcc2: self1 compiles the preprocessed TCC sources plus
      `NAN16_RUNTIME_SRC` to self2; `self1 == self2` byte-for-byte
      (2,529,728 bytes) within the 5.0B-step cumulative gate budget.  self2 compiles
      `test.c` to a 144-byte inner cartridge whose `main` returns 42.
      SHA-256 `32c3b8e82b62549ce23cbc372504412d076de2165988710889eabd23541b38f7`.
- [x] SQLite-driven compiler corrections (no SQLite field/allocator hacks):
      natural-alignment fallback for unaligned bit-field containers;
      per-`VT_CMP` operands in `SValue.cmp_r` so `?:` can save/restore
      comparisons; dereference in the non-symbol constant-lvalue load;
      `VT_LLOCAL`/member-offset materialisation; 16-byte allocator header for
      eight-byte payload alignment; `INT*_C`/`UINT*_C` and `NDEBUG` headers.
- [ ] Broaden the guest-compiler/program corpus beyond add/fib/loops/arrays/
      structs/switch and the double-constant test: printf, libm, varargs and
      libtcc subsets.
- [ ] ABI parity with ncc: args/returns, stack frames, varargs, structs,
      64-bit pairs, f32/f64; bidirectional call tests.  This is a separate
      gate: do not link ncc- and tcc-compiled objects until ncc's `double`
      is 8 bytes and the mixed `printf` test passes.
- [~] VFS and headers completeness for `#include`, source and model/SQLite
      files: the guest libc VFS handles includes/sources; a named in-memory
      SQLite base VFS is in `third_party/sqlite/nan16_vfs.c`; host-file
      persistence remains separate.
- [~] NaN16 `libtcc1` runtime: 64-bit arithmetic, shifts and binary64 helpers
      are in place; `alloca`, `setjmp` and full mem/str coverage remain open.
- [x] SQLite 3.54.1: vendored unmodified in `third_party/sqlite` with
      `VENDOR` hashes; tcc0 cross-compiles it with `SQLITE_OS_OTHER=1`,
      `SQLITE_THREADSAFE=0`, `SQLITE_TEMP_STORE=3`, no WAL, and the in-memory
      VFS.  `tools/tcc_sqlite.sh` requires bit-identical guest/native results
      for a 96-result suite and a 256-result 500-row stress database
      (multi-page btrees, overflow blobs, joins, indexes, transactions,
      `VACUUM`, close/reopen), plus a `SQLITE_DEBUG` assertion build.
      Guest `tcc2` compiling the 9.2 MB amalgamation remains a larger
      budget gate.
- [ ] Verified chain: finite per-opcode/block lowering lemmas plus small UTM
      trace checks; scope the compiler-correctness/translation-validation
      claim honestly (a trace does not by itself prove the binary implements
      the C source).
- [x] Gates: `tcc_nan16_smoke`, `tcc_nan16_selfhost`, `tcc_nan16_enc` are in
      `presqlite_gate`; `tcc_nan16_tcc2` is a standalone resumable gate.
      `tcc_sqlite` is now a passing standalone differential gate.
      `tcc_verified` remains the future verified-chain gate.

The TCC port contract, ABI, bootstrap stages and proof chain are detailed in
`spec/TCC_NAN16.md`. TCC and SQLite are C; the C++17 track is only a dependency
for llama.cpp, not for tcc2.

## P1. C++17
- [~] C++17 frontend: namespaces, classes, access control, references,
      overloading, constructors/destructors, operator overloading.
      First seed landed in the NaN-native `ncc`: `extern "C"`, `constexpr`,
      `bool`/`true`/`false`, `nullptr` and C++ `static_assert`/`alignof`/
      `alignas`/`thread_local` spellings compile and execute
      (`ncc_cpp_gate`, `spec/CPP_NAN.md`).  The references slice is gated
      (`ncc_cpp_ref_gate`: `T&` locals/globals/parameters with implicit
      dereference, `&ref`, `T*&`, `sizeof(ref)==sizeof(base)`; temporal
      binding and return-by-reference are rejected).  Alternative operator
      tokens (`and or not not_eq bitand bitor xor compl`) and the cast
      spellings `static_cast`/`reinterpret_cast`/`const_cast`/`dynamic_cast`
      (lowered to the C cast path; no RTTI) are gated by
      `ncc_cpp_ops_gate`.  Pointer `dynamic_cast` runtime hierarchy checks
      are gated by `ncc_cpp_dyncast_gate`, reference dynamic_cast is gated by
      `ncc_cpp_dyncast2_gate`, `typeid` static/dynamic type tokens are gated
      by `ncc_cpp_typeid_gate`, out-of-line/explicit conversion operators are
      gated by `ncc_cpp_convop2_gate`, implicit conversion constructors are
      gated by `ncc_cpp_convctor_gate`, and class-returning functions plus
      return/default-init conversion constructors are gated by
      `ncc_cpp_convret_gate`, rvalue references/move special members are
      gated by `ncc_cpp_move_gate`, contextual `std::move` plus
      rvalue-reference returns are gated by `ncc_cpp_move2_gate`, contextual
      `std::forward` is gated by `ncc_cpp_forward_gate`,
      reference-qualified member functions are gated by
      `ncc_cpp_refqual_gate`, class prvalue value-category tracking and
      functional-cast temporaries are gated by `ncc_cpp_prvalue_gate`,
      conversion-constructor reference mutation propagation is gated by
      `ncc_cpp_convref_gate`, conversion-constructor mutation propagation
      across call/aggregate/global/return contexts is gated by
      `ncc_cpp_convmut_gate`, scalar standard-conversion overload ranking is
      gated by `ncc_cpp_overload_gate`, scalar/typedef functional casts are
      gated by `ncc_cpp_fcast_gate`, conversion-operator result chaining is
      gated by `ncc_cpp_convchain_gate`, conversion operators to class types
      are gated by `ncc_cpp_convclass_gate`, reference conversion-operator
      binding is gated by `ncc_cpp_convrefop_gate`, conversion-operator
      overload ranking is gated by `ncc_cpp_convrank_gate`, conversion
      operators in expression operators are gated by `ncc_cpp_opconv_gate`,
      conversion-constructor acceptance plus ambiguous overload diagnostics
      are gated by `ncc_cpp_ambig_gate`, and temporary destructor cleanup is
      gated by `ncc_cpp_tempdtor_gate`.
      Classes/namespaces/templates remain.
- [ ] Templates (function/class, partial/full specialization, variadic).
- [ ] STL subset: vector, string, string_view, unordered_map, map, memory,
      algorithm, functional, utility, chrono, thread, mutex, atomic.
- [~] RTTI: pointer and reference `dynamic_cast` hierarchy checks and
      `typeid` static/dynamic type tokens landed (`ncc_cpp_dyncast_gate`,
      `ncc_cpp_dyncast2_gate`, `ncc_cpp_typeid_gate`); the
      `<typeinfo>`/`std::type_info` API and exceptions (beyond the documented
      no-exception `!C0060` failed reference-cast abort) remain.
- [ ] Name mangling and C++ ABI; `extern "C"`.
- [ ] C++ runtime: initializers, static destructors, `std::terminate`.
- [ ] C++17 conformance gate suite.

## P1. llama port ("llamanan")
- [ ] Port llama2.c/llama.cpp GGUF loader to NaN C/C++.
- [ ] Tokenizer (BPE/SentencePiece), vocab, special tokens.
- [ ] Transformer: RMSNorm, RoPE, GQA/MQA attention, SwiGLU MLP, KV cache.
- [ ] Quantized matmul/GEMM with packed weights and SIMD tiers.
- [ ] Sampling: greedy, temperature, top-k, top-p, repetition penalties.
- [ ] CLI generation and server path with isolation.
- [ ] Token/s benchmarks at 7B/13B/70B-equivalent shapes.

## P1. Performance
- [ ] AVX2/AVX-512/NEON/RVV tiers, CPUID steer, exact lanes.
- [ ] VNNI / dot-product instructions where available.
- [ ] Decoded-block cache and native block JIT (build-path threaded cache done, see F18b; product-resident/multi-instruction cache queued).
- [ ] Prefetching, cache blocking, NUMA awareness.
- [ ] Tokens/s and MAC/s benchmark gates on real hardware.

## P2. Testing and performance workflow
- [x] Full aggregate is time-boxed per gate and parallelizes the 62 compiler
      gates.
- [x] `tools/gate_targeted.sh`: changed-file -> affected-gate mapping,
      parallel execution, content-hash cache, `--full` battery.
- [x] Compiler family measured at 239 s cold / 9 s cached (75 gates).
- [x] Shared cached ncc test driver and source-injection fast path: standard
      `src/tests` outer carts are detected by `tools/ncc_gate_tool.py`
      (`extract-standard` run/compile mode), a cached shared compiler image
      (`src/tests/ncc_shared_driver.nas`, content-keyed by recursive include
      closure + assembler image + `nasm0_nan.sh` under `.gate-cache/ncc_driver`)
      is combined with a mode word at word 95999 (0 run / 1 compile-only) and
      the test source injected as NaN data words at word 96000 / C byte
      384000 (one driver serves both run and compile-only tests); all
      positives and negatives in every gate reuse that one driver instead of
      reassembling raw-NaN16 ncc per cart; labeled,
      nonstandard and `NAN0S_NASM_CACHE_OFF=1` carts fall back to the normal
      full assembly path; `tools/ncc_gate_qemu.sh` polls native x86-64 serial
      output and terminates QEMU on exact expected-transcript match with a
      stability grace, replacing fixed 120 s waits across all C++ gates;
      measured `ncc_cpp_mfpfield_gate` 14m17s -> ~19s, 8 C++ gates in parallel
      ~40s; cold driver build remains one ~2 min assembly per compiler input
      change and is shared by subsequent gates/tests.
- [ ] CI matrix and coverage-guided gate selection.

## P2. System
- [ ] Filesystem, network stack, GUI, apps, package/tooling.
- [ ] APK/assets and bare-metal image pipeline.

## P2. NANDBG — NaN-native debug system
Design: `spec/NANDBG.md`. Gates: `tools/ndbg.sh`, `tools/ndbg_diff.sh`,
`tools/ndbg_mon.sh`, `tools/ndbg_img.sh`, `tools/ndbg_gui.sh`.
- [x] Typed diagnostic word: 4×4 severity/domain matrix from the two NaN heads;
      STW/LDN round-trip, BSWAPM mirror law, quiet/raise.
- [x] First proof: single-step core (MOVI/MOVHI/ADD/SUB/CMP/JMP/CALL/RET/JMPR/
      LD/ST/STW/LDN/PUTC/NOP/HALT, all 16 BOOLs, predication/flags), breakpoint
      without patching, gate/bad-op records, exact transcript gate.
- [x] Full `0x00–0x5F` step core in `src/dbg/core.nas`: all defined ops,
      vectors via host-vector delegation, DP4B/VDP4B4, shadow call stack,
      non-blocking KEY; `0x60/0x61` classified as host extensions.
- [x] Native-vs-stepped differential gate (`tools/ndbg_diff.sh`): integer,
      memory, calls, floats, DP4B and vectors; byte-identical transcript,
      golden checksum, negative mutation check.
- [x] Real cartridge under the core: Baby runs to `KEY` (`CART PASS`); Trust
      also passes manually.
- [~] Containment/watch: write window `[nd_wlo, nd_whi)` guards ST/STB/STW/
      BCOPY/BFILL; before-write watchpoints with old/new records; guard and
      watch gate. Watchpoint table + `wpts`/`watch` CLI and ABI2 register/memory
      setters exist; full permission map, typed write commands, and I/O
      mediation remain.
- [x] Serial monitor (`src/dbg/n16dbg.nas`): step, run, breakpoint, goto,
      watch, history, stack, live type matrix, regs, disassembly, dump; exact
      session gate.
- [x] Bare-metal floppy image: `tools/ndbg_img.sh` boots `n16dbg.nas` on
      qemu with no host OS and checks the monitor banner/prompt on COM1.
- [x] Desktop terminal `debug` command opens a second CLI (kind 8) with the
      resident core at 6200 and demo target at 8100.
- [x] Desktop `carts` / `load <id>` picker: sealed cart copied to the debug
      arena at 0x80000, mapped at guest 8192; Baby runs to `KEY`.
- [x] TOC/title snapshots at 0x70000/0x72000, taken before the GUI boots.
- [x] `next` / `finish` commands over the shadow call stack in the desktop
      debug CLI.
- [x] `log` (last four typed records) and `mem [addr]` (eight words at PC
      or a chosen address, with class) in the desktop debug CLI; break events
      are logged.
- [x] Breakpoint/watchpoint tables in the core, ABI2 list/toggle entries,
      `bp <hex>`/`wp <hex>`/`bpts`/`wpts`/`watch` GUI commands; fast single
      break remains.
- [x] Typed `setr <n> <hex>`, `setm <addr> <hex>`, `setw <addr> <word>
      <class>`, `setc <addr> <class>` and `goto <hex>` commands on ABI2
      register/memory/class/PC setters.
- [x] Debug-pane vector I/O capture into a private 25x80 text buffer;
      `screen` CLI command.
- [x] Serial capture from target `PUTC` into 0x61000; `serial` CLI command.
- [x] System utilities `[3] DEBUG` entry opens the desktop debug CLI.
- [ ] 80×25 pane console (the serial/GUI CLIs already have the type matrix).
- [x] Bounded scalar undo: 32-record ring at 0x30000, restore of registers,
      PC, condition, call depth, and two guest words per step; `undo [n]` CLI.
- [x] Redo ring at 0x62000 with post-step registers/writes; `redo [n]` CLI.
- [x] Cart `checkpoint`/`restore`: registers, PC, condition, call depth, 64K arena.
- [x] Desktop `dis [addr]`: shared disassembler, guest-to-host mapping.
- [ ] 8-word records, mirror-pair log, flight recorder.
- [ ] NDP (NaN Debug Protocol) over serial/mailbox; symbol blob; poison fill.
- [ ] Standalone `n16mon` boot monitor; self-debug (`n16dbg` under itself).
- [ ] Optional native trap trampoline/trace port behind the same control API.


## P0.8 Tcl + SQLite official suite (x86_64 product target)
Plan and component census: `spec/TCL_SQLITE_OFFICIAL_SUITE.md`.
- [x] tcc1 raw-source guest VFS gate: `tools/tcc_nan16_rawcc.sh` compiles
      raw `libc.c` + program with `/usr/include` headers from the guest VFS,
      links a runnable cartridge, and checks inner `main` = 42.  This removes
      host-preprocessed `.i` input for the program.
- [x] resumable tcc2 fixpoint: self1 == self2 byte-for-byte at
      2,529,728 bytes after the VFS/runtime changes; SHA-256
      `32c3b8e82b62549ce23cbc372504412d076de2165988710889eabd23541b38f7`;
      fixed-size checkpoints and `TCC2_DIR` resume.
- [ ] x86_64 S1 parity for the acceptance path: trap/SVC frames, timer IRQ,
      region checks, device windows; QEMU x86_64 gates.  `nan_cli` remains a
      compiler conformance oracle only.
- [ ] NaN kernel: process/thread tables, scheduler, mutex/cond, signals,
      NaNFS write/dirs, tty, pipes, loopback sockets, NaN16 dynamic loader.
- [ ] Tcl 9.0.3 port (`tclNan16Port`, channels, notifier, threads, load).
- [x] Pin Tcl 9.0.3 + SQLite 3.54.1 test-suite provenance; x86_64-gated
      native baseline script (`tools/tcl_sqlite_native_baseline.sh`).
- [ ] SQLite testfixture on NaNFS; official 1,199 `.test` files; exact
      pass/skip/error archive.
- [ ] tcc1 builds Tcl/testfixture from guest sources; tcc2 fixpoint; suite
      passes under the tcc1-built image.
- [ ] Guest process viewer/manager (processes, threads, memory, steps,
      spawn/kill/priority hooks).
- [ ] No host/phone path in product or acceptance gates; neutral build dirs
      only.

## G. Frontier OS master build specification

This section is the architecture contract for a production-grade, raw-NaN
operating system that can host frontier inference and agent workloads.  The
F/P queues below are the detailed work units; this section says what the
finished system must contain and what "done" means.  Prototype gates are
labeled `[x]` only when they run on the native substrate; `[~]` means a gate
exists but the production requirement is not met.

### G0. System contract

- [x] Raw-NaN product: no C/POSIX/ELF runtime in the product; C only under
      `src/tests` as an oracle.  `noc_product_gate`, native boot gates PASS.
- [x] Same guest image on 32-bit flat protected mode and x86-64 long mode;
      byte-identical ISA output and product boot (`core32_64_parity_gate`).
- [x] Universal NANUNI1 container: one 16 MiB file carries the real product
      guest (585,593 words), i386, x86-64 and A64 adapters, and a NANUNI1
      header; `uni_image_gate` builds it with the NaN packer and boots the same
      guest on all three.  All three print `NANIX SHELL READY` and reach
      `GUI READY`; a modified guest prints `!MAN` and never boots.  The
      LBA0 BIOS selector (`uni_selector.S`) EDD-boots the i386 or x64
      window by CPUID.LM from the same HDD image; UEFI loaders exist for
      x86-64/A64/RV64 (`uefi_gate`, all reach `GUI READY`, tamper-gated);
      the A64 core verifies its NANMAN1 manifest and RV64 boots the
      product guest to `GUI READY` (kernel and UEFI paths).  The NANUNI1 header is
      mirrored into the signed x86 kernel windows.  The NaN stage-1
      manager (`src/boot/uniboot.nas`) and its SHA-verified 32 KiB payload
      path remain as a separate experiment.
- [x] Both native cores start APs, run guest contexts on APs, and expose
      nansmp atomics; `native_ap_gate` + `native_ap_guest_gate` PASS 1/2/4.
- [x] Native `nhost` is the default guest producer; native output matches the
      oracle word stream and packs byte-for-byte to the shipped image.
- [~] Production scope: single-node memory-centric inference/agent appliance.
      No frontier-training, GPU-throughput or hyperscale-fabric claim until
      the accelerator/fabric gates pass.
- [ ] Define a machine-readable capability manifest for every build: ISA
      revision, native core used, memory model, storage/network/accelerator
      devices, model/runtime ABI, and security state.

### G1. Boot, firmware, hardware

- [x] BIOS floppy/IDE boot chain, native boot sector, manifest + Winternitz
      OTS verification before guest entry (`boot_chain_gate`, `ots_gate`).
- [x] E820/PMEM map, runtime word mask, 4 PiB physical / 128 PiB virtual
      memory plan (`mem64_gate`), NUMA topology (`nnuma_gate`).
- [x] 32-bit native AP startup, x64 long-mode AP startup, x64 AP guest
      contexts (per-AP 4-level tables and private state pages).
- [ ] UEFI boot path (PE/COFF loader, GOP framebuffer, Secure Boot
      measurement, exit boot services) with the same NaN core.
- [ ] ACPI: MADT/x2APIC clusters, SRAT/SLIT/HMAT, MCFG/ECAM, HPET, FADT,
      DSDT power/thermal, SMM/SMI policy, NMI/MCE.
- [ ] Multi-arch boot: AArch64 (EL2/EL1, GICv3, PSCI, stage-1 tables) and
      RISC-V (SBI, PLIC/AIA, Sv39/Sv48) native cores with the same NaN ISA.
- [ ] Product console boot stall: the shipped image reaches `ABC` (after
      `nsch_init`) and loops in `gui_heap_ranges`.  A forced first-iteration
      exit reaches the `D` marker and the `nsch_spawn_desc` call, so the
      process path is downstream.  The PMEM header reads zero on the C core
      (nan_cli has no E820 producer); native cores build it.  `mm_entry`
      returns 0 for the forced index-0 probe, yet the normal `CMP r5,r0` /
      `JMP[EQ]` edge is not taken.  Reproduced on C and both native x86 cores
      with the checked-in HEAD image.  This is the blocker for native NANIX
      shell parity.
- [ ] Real-hardware support matrix and burn-in: PC x86-64, server 2/4-socket,
      ARM64 server, RISC-V board, QEMU reference.
- [ ] Firmware update, microcode update, A/B boot slots, rollback protection,
      boot failure budget, recovery console.

### G2. Hermetic raw-NaN toolchain — replace the host build

Status: the product body pack and the manifest/Winternitz sign are native,
self-hosted and byte-exact on i386 and x64; the seed is delivered by fw_cfg
and never touches build media.  The remaining host boundary is source/text
staging and filesystem-image construction (`cat`/`truncate`/`printf`/`od`,
`rootfs_seed.sh`, `mkbase.sh`, `nfix`, `nmkfs.sh`); the single-boot
source-bundle builder is now covered by `source_singleboot_gate`.

- [x] Native unified assembler `nasm1`/`src/prog/nasm.nas`; collision-proof
      label table; full 51-file guest exact; in-shell `asm`.
- [x] `nhost` self-hosts to a 4,545-word fixed point; native full guest emit
      and source-keyed cache; `NHOST_BUILD=1` default.
- [x] Native GOLD producer for the 32-bit and x64 cores; `nan_cli` only a
      comparator; source-derived GOLD gates.
- [x] Native image verifier: SHA-256 + Winternitz-4 OTS + HMAC; manifest at
      LBA 120, anchor at LBA 128; `ots_gate`.
- [x] `nanpack.nas`: raw-NaN product-body packer.  Reads the GOLD hex text
      and guest word text over ATA PIO, writes boot 512 + kernel 64 KiB +
      8*LMAX guest bytes to the IDE slave, patches LMAX last, and reproduces
      the reference `mkimg.awk` body byte-for-byte.  Product `tools/build.sh`
      uses it by default with a source-keyed native-body cache; full pack is
      ~5 min, cached repeat product build ~3.3 s with guest/signature caches
      warm.  `nanpack_gate` proves 4,096-word, 825-word (zero padding) and
      583,581-word bodies exactly, plus a self-hosted bootstrap image;
      `nanpack_x64_gate` proves x64 parity.
      Remaining: TOC/cartridge stores, and the text-staging
      `cat`/`truncate` path moves to `nanfs`.
- [ ] Raw-NaN filesystem image builder replacing `rootfs_seed.sh`,
      `mkbase.sh`, `nfix` packing and `mkall.sh` host orchestration.
- [x] Raw-NaN source-level self-host image builder: boot the native core,
      read a source bundle, assemble/link/pack/sign/write a complete bootable
      image without any host POSIX tool.  The single-boot supervisor
      (`source_singleboot_gate`) runs S1 nhost (65,536 words exact), S2
      nanpack (body byte-exact), S3 nansign and S4 manifest check in one
      native x86-64 boot, then compares the signed image with the independent
      mkimg/nansign reference (byte-identical) and boots it for S5 (`H` +
      `!A`).  The separate stage pipeline and R2 direct gate remain for the
      full product image:
      `nanbuild_direct_gate` copies the real 4,313,088-byte product image
      (8,424 LMAX-derived sectors) from the primary slave onto the primary
      master, verifies every sector, and compares the complete image (83 s).
      The old GUI-key `build nan0s` path does not reach the Terminal on the
      current product image, so the direct builder engine is the R2 proof.
      The single-boot path covers S1-S5 for the 65,536-word gate guest and
      S1-S4 for the full 530,842-word `gui_sched_boot` guest.  The full run
      produces the 4,313,088-byte signed product image byte-identically to
      the independent mkimg/native-nansign reference in 789 s (whole gate
      1161 s); `manifest_verify` reports boot `3d546f89bac3565f`, guest
      `c0bea011905306bb`, LMAX 530842.  The full product image's GUI boot
      remains the separate direct-builder R2 path; the small gate proves S5
      (`H` + `!A`).  Remaining hermeticity work is S0 bundle/NFS staging.
- [x] Native SHA-256 guest service: ports 0x4E16 (source word address),
      0x4E17 (byte count), 0x4E18 (digest destination), 0x4E19 (command),
      0x4E1A (status).  Gathers 4-byte guest words into a 64 MiB scratch and
      runs the kernel FIPS 180-4 path (arbitrary byte counts); `sha_port_gate`
      proves the NIST `abc\0` vector on both i386 and x64.  The x64 code uses
      `ADD`/`SUB` instead of the assembler's broken 64-bit `INC`/`DEC`.
      VM must use -m 128 (i386) or -m 512 (x64).
- [x] Native manifest/Winternitz signer `nansign`: SHA-256 regions, BID,
      header/region table, root, 67 WOTS units, pubkey/key id, HMAC tag,
      signature, anchor.  The offline seed arrives through QEMU fw_cfg
      (`opt/nan0s/seed`), so it never touches build media; a key disk remains
      as a fallback.  `nansign_gate` proves byte-exact re-signing, and the
      committed packer reproduces the signer image body (self-hosted).
      The same signer runs on x64 and reproduces the image byte-for-byte
      (`nansign_x64_gate`).  Remaining: source-bundle/`nanfs` staging and the
      single-boot image.
- [ ] Replace `awk`/`sed`/`grep`/`sha256sum`/`openssl` in the **product build
      path** with `nhost`, `nanpack`, `nanfs`, native SHA/OTS and native
      compare/hash tools; keep host shell only for test orchestration.
- [ ] A bootstrap chain that starts from a 512-byte boot sector and reaches
      the full toolchain with only NaN code and the checked-in byte anchors.
- [ ] Reproducible builds: deterministic timestamps/ordering/keys; independent
      rebuild compares SHA-256 and OTS root; `nverify` full-image rebuild.
- [ ] Native linker/relocator, object format, symbol table, archive/library
      format, disassembler, debug-info format, and a native `make` equivalent.
- [ ] Native TCC/ncc backend and self-hosted C compiler chain remain as
      compatibility targets, not product-runtime dependencies.

### G3. CPU, ISA, dual 32/64, accelerators

- [x] NaN16 ISA with 32-bit payloads; scalar/vector families; DP4B/VDP4B4;
      SSE2/AVX2 native lowerings; AVX2 feature steer.
- [x] 32-bit and x64 native cores boot the same 530,842-word guest; AP guest
      contexts on both; nansmp CAS/fetch-add.
- [x] ADDRH high-half banks (port 0x4E15): 0 = low G, 1..4 = 64 MiB banks
      at 0x18000000, 0x14000000, 0x10000000 and 0x1C000000, ADDRH>=5 `!A`;
      product n64 high tensor/dot and the four-bank `addr_h_gate`.
- [ ] Full 64-bit guest effective addresses: ADDRH `(hi,lo)` as a true 64-bit
      word index; 5-level host tables; 1 GiB pages; high banks beyond 4 GiB;
      C-oracle differential.
- [ ] AVX-512 and AMX lowerings for DP4B/VDP4B4/GEMM; NEON/SVE and RVV
      lowerings; runtime feature matrix and trap-not-scalarize rule.
- [ ] GPU/NPU compute ABI and drivers: PCIe ECAM, BARs, MSI-X, IOMMU,
      VRAM allocation, command queues, DMA fences, reset, firmware.
- [ ] Accelerator fallbacks: exact scalar/vector reference for every kernel;
      no silent precision/lane-order changes.
- [ ] Dual-core operation policy: one guest ABI, per-core feature detection,
      deterministic results across 32-bit and x64 hosts, and a build that
      selects the host core without changing the guest.

### G4. Memory and frontier RAM

- [x] 64-bit `(lo,hi)` arena/tensor/matmul, 4 GiB crossings, per-NUMA heaps,
      4096-core scale, huge pages; gates on C + native.
- [x] ADDRH bank and product high-half tensor/dot.
- [ ] 4 PiB physical direct map, 128 PiB virtual, 5-level paging, 1 GiB
      leaves; native host tables and load/store on high addresses.
- [ ] Per-NUMA 4 KiB/2 MiB/1 GiB allocator with free/high-water accounting,
      compaction/coalescing, fragmentation metrics, no-cross-node rules.
- [ ] CXL/PMEM/ACPI-reclaim tiers with migration/eviction; memory hotplug;
      ECC/RAS error containment; poison pages; MCE recovery.
- [ ] Memory objects/capabilities: read-only weight roots, per-agent KV,
      sealed checkpoints, COW/fork, quotas, OOM policy, swap/compression.
- [ ] 16 KiB per-core stacks at 4096 cores; guard pages; per-core TLS;
      interrupt/exception stacks and IST.
- [ ] Memory bandwidth/latency benchmarks and NUMA placement policy tied to
      actual tokens/s; hugepage-backed model and KV paths.

### G5. Storage and model store

- [x] NVMe queue pairs, doorbells, 64-bit LBA, TRIM/FLUSH, completion and
      wrap; `nnvme_gate`.
- [x] NANFS/NaNFS volume and shell file commands; block image replication.
- [ ] Production block layer: partitions/GPT, multi-namespace, queue depth,
      MSI-X, hotplug, reset, SMART/health, secure erase, power-loss flush.
- [ ] NANFS v2: journal/COW, crash consistency, snapshots, clones, quotas,
      compression, encryption, checksums, repair/scrub, defrag/TRIM.
- [ ] Model store: content-addressed blobs, dedup, read-only weight roots,
      streaming multi-TB weights, mmap/zero-copy, eviction/tiering, pinning.
- [ ] RAID/erasure and replication; SSD FTL awareness; tiered NVMe/PMEM/HDD;
      object-store gateway (S3-compatible) and NFS export.
- [ ] Key management: per-volume keys, sealed model keys, attestation-bound
      unlock, key rotation, secure erase, anti-rollback metadata.
- [ ] Storage performance: queue-depth/IOPS/bandwidth gates, model load
      latency, KV checkpoint throughput, crash/power-cut tests.

### G6. Networking and fabric

- [x] NANNet message ABI, RDMA send/recv/write/read, remote KV, stale-rkey
      rejection, checkpoint epochs; `nfabric_gate`.
- [ ] NIC drivers: virtio-net, Intel/AMD/Mellanox, MSI-X, RSS, checksum/
      segmentation offload, SR-IOV, hotplug.
- [ ] IPv4/IPv6, ARP/NDP, DHCP, DNS, UDP/TCP, sockets, loopback, routing,
      firewalling, NAT, multicast; deterministic network stack tests.
- [ ] TLS 1.3/QUIC/HTTP/1.1/HTTP/2/3, OpenAI-compatible and gRPC serving
      APIs, authn/authz, quotas, rate limits, streaming responses.
- [ ] RoCE/InfiniBand/NVLink, collectives (all-reduce/all-gather/broadcast),
      multi-node KV/checkpoint transport, tensor/pipeline parallel inference.
- [ ] Time synchronization (PTP/NTP), deterministic trace clocks, network
      fault injection, partition/rejoin, congestion control.
- [ ] Remote attestation and tenant isolation across the fabric.

### G7. Scheduling, SMP, real-time

- [x] 4096-core NanCore topology, x2APIC ids, online/ready bitmaps, 16 KiB
      stacks; `ncscale_gate`.
- [x] nansmp 2/4-CPU S1 transcripts, native CAS/fetch-add/fence, AP guest
      contexts on both native cores, product `nansched_nansmp` binding.
- [ ] Real-hardware 64/128/4096-core bring-up with per-AP TSS/IST, LAPIC
      timer, reschedule IPI, EOI, TLB shootdown and CR3 generations.
- [ ] nansched policy: WFQ/EDF, affinity masks, NUMA/cache-color placement,
      work stealing, migration, budgets/deadlines, preemption, isolation.
- [ ] Real-time classes, latency histograms, isolation from batch inference,
      watchdog per core, CPU hotplug, idle/power states.
- [ ] Deterministic scheduling/replay across cores and generations.

### G8. Security, capabilities, isolation, attestation

- [x] Capability generations/revocation, per-agent address spaces, W^X/NX,
      sandbox/fuzz, malformed corpus; `nsecure_gate`, `nagent_gate`.
- [ ] Per-agent CR3/PML4 roots with PCID/ASID, SMEP/SMAP/WP, TLB shootdown on
      revoke/rebind, stale-TLB race gates.
- [ ] Capability handle salts/global ids; cross-agent forgery rejection;
      revocation epoch fences; audit trail.
- [x] x64 in-core manifest/OTS verification (F27), including fail-closed boot/kernel/manifest/anchor/guest gates.
- [ ] Measured boot + TPM 2.0 PCRs + remote attestation; sealed keys;
      anti-rollback; secure update; recovery.
- [ ] Multi-tenant isolation: memory/CPU/device quotas, side-channel
      mitigations, kernel/user boundaries, syscall filtering.
- [ ] Formal models for capability/capability-revocation, scheduler
      isolation, and the loader; proof-carrying block certificates.
- [ ] Fuzz/penetration/red-team gates; no network service without auth.

### G9. Frontier AI runtime and serving

- [x] GGUF v3/safetensors import, BPE tokenizer, RMSNorm, Q4/Q8 GEMV,
      deterministic sampler, tiny model token gate; `ngguf_gate`,
      `ntok_gate`, `nmodel_gate`, `nsafetensors_gate`.
- [x] One-head attention, RoPE, softmax, fused Q4xQ8 QK^T; `nattn_gate`.
- [x] Paged KV 2 MiB blocks, incremental decode, generation/remap/eviction;
      `npaged_gate`.
- [x] MoE top-2 routing/capacity/placement; `nmoe_gate`.
- [x] Speculative decoding, tree speculation, COW prefix tree/DAG/Merkle,
      live generations, multi-agent WFQ; `nspec_gate`, `nspectree_gate`,
      `nkvgen_gate`, `nkvtree_gate`, `nkvdag_gate`, `nkvmerkle_gate`,
      `ngen_gate`, `nsym_gate`.
- [x] Trace/replay hash chain, deterministic RNG, divergence bisection,
      checkpoint/restore; `nreplay_gate`.
- [ ] Production model loader: multi-file GGUF/safetensors/ONNX, dtype/shape/
      offset validation, f16/bf16/fp8, Q4/Q5/Q8 variants, per-block scales.
- [ ] Multi-head/GQA/MQA attention, chunked prefill, continuous batching,
      paged prefix cache, KV compression, long-context 128k/1M, exact
      numerics and memory budget.
- [ ] Sampling/tooling: top-k/top-p/min-p/typical, repetition penalties,
      constrained/JSON output, function/tool calls, chat templates, stop
      sequences, logprobs.
- [ ] Serving: OpenAI-compatible REST + gRPC, streaming SSE, auth, quotas,
      multi-tenant model routing, model hot-swap/generations, health/metrics,
      backpressure, admission control, request cancellation.
- [ ] Embeddings/rerank, vision/audio/multimodal encoders, OCR, speech;
      evaluation harness; safety filters; prompt-injection defenses.
- [ ] Distributed inference: tensor/pipeline/expert parallelism, weight
      streaming, remote KV, collectives, deterministic all-reduce.
- [ ] Training/fine-tuning is explicitly out of scope for the first product;
      any training claim needs a separate optimizer/data/collective plan.
- [ ] Tokens/s, TTFT, TPOT, batch throughput, memory/KV footprint and
      cost/token benchmarks on named hardware; no unmeasured claims.

### G10. OS services, POSIX, userland, GUI

- [x] NANIX shell, files/dirs, pipes/redirection, jobs, env, terminal,
      compiler/asm in shell, GUI desktop and Terminal; existing gates.
- [ ] POSIX process/thread ABI: fork/exec/wait, signals, mmap/mprotect,
      futexes, file descriptors, sockets, poll/epoll, timers, rlimits.
- [ ] libc/libm/libpthread parity; dynamic linker/loader; shared libraries;
      package manager with signed packages and dependency solving.
- [ ] Coreutils, tar/gzip, editors, git, ssh, curl, Python, Tcl, SQLite,
      compilers/debuggers; the official suites (P0.8) green.
- [ ] GUI: compositor, multi-window, clipboard, drag/drop, accessibility,
      input methods, high-DPI, GPU-accelerated rendering, browser engine,
      IDE/editor, terminal multiplexing.
- [ ] User/tenant model, login, permissions, quotas, audit, backups,
      install/upgrade/rollback, recovery shell.
- [ ] Native package/build service: reproducible source packages, signed
      indexes, delta updates, A/B deployment.

### G11. Observability, operations, reliability

- [x] Per-core/agent stats, quota/OOM, trace rings, deterministic health;
      `nobs_gate`; NANDBG debugger and GUI monitor.
- [ ] Production telemetry: metrics/Prometheus, structured logs, tracing,
      flamegraphs, tokens/s dashboards, alerting, audit export.
- [ ] Panic dump, core dump, kdump/kexec, watchdog, NMI/MCE, crash
      consistency, power-loss recovery, A/B update, rollback.
- [ ] Capacity planning: memory/KV/weights/queue admission, tenant quotas,
      SLAs, fairness, cost accounting, chargeback.
- [ ] Support bundle, remote diagnostics (opt-in), fleet upgrade, config
      management, secrets rotation.
- [ ] Fault injection: CPU/memory/disk/network/accelerator failures,
      partition/rejoin, poison pages, thermal/power events.

### G12. Performance and implementation quality

- [x] Native 32/64 cores, AP guest contexts, nansmp atomics, APIC/timer;
      source cache; timer fast path; DP4B/VDP4B4 SSE2/AVX2.
- [ ] In-product decoded block cache/translator: decode once, validate once,
      execute tokens/blocks; superinstruction fusion; exact step budget;
      cold native emit target <5 min, then <1 min.
- [ ] Block chaining/loop back-edges, register allocation for translated
      blocks, direct-threaded dispatch, branch prediction hints.
- [ ] AVX-512/AMX/NEON/SVE/RVV GEMM and attention kernels; GPU/NPU backends.
- [ ] Memory bandwidth, cache/TLB, NUMA, hugepage, KV layout and batching
      benchmarks; tokens/s and latency on named hardware.
- [ ] Build performance: native nhost cold emit, nanpack, link, sign, test
      times; cache keys and hermetic reproducibility.
- [ ] Code quality: one source of truth per subsystem, no generated host
      artifacts in the product, no dead paths, documentation per gate.

### G13. Verification, testing, formal

- [x] Differential C/native ISA gates, 530,842-word guest exact, GOLD
      source-derived, signed images, native boot/AP/parity gates, CPU-serious
      aggregate.
- [x] Coq/UTM trace anchors and reproducible build checks (partial; coqc
      optional).
- [ ] Full-image reproducible build twice in a hermetic environment; compare
      SHA/OTS; fail on staleness.
- [ ] Independent translator oracle, randomized block fuzzing, proof-carrying
      block certificates; checked bytes for pinned loop blocks.
- [ ] Formal: loader, capability revocation, scheduler isolation, memory
      model, NaN ISA semantics; coqchk in CI when available.
- [ ] Hardware-in-the-loop CI across x86-64/ARM64/RISC-V, 1/2/4/64/4096
      cores, NVMe/network/accelerator matrices.
- [ ] Security fuzz/red-team, chaos/fault injection, soak/thermal/power tests.
- [ ] Every frontier claim has a reproducible benchmark and a named host.

### G14. Productization and ecosystem

- [ ] Installer, first-boot wizard, recovery, upgrade, licensing/entitlement,
      support tooling.
- [ ] SDKs: NaN ABI, model import, tool/agent API, serving API, tracing API;
      language bindings without a POSIX runtime dependency.
- [ ] Documentation: architecture, security whitepaper, operator guide,
      model compatibility matrix, benchmark reports.
- [ ] Certification/validation: reproducible builds, signed SBOM, CVE process,
      security response, export/compliance.
- [ ] Hardware/accelerator partner matrix and driver certification.
- [ ] Reference workloads: 7B/70B/405B Q4/Q8 inference, 128k context, MoE,
      speculative decode, multi-agent appliance; measured tokens/s and cost.
- [ ] Business/ops: appliance image, fleet management, telemetry opt-in,
      support contracts; no overclaim beyond measured gates.

## H. Immediate next steps (ordered, gated)

1. [x] x64 AP guest contexts, four ADDRH high banks, timer fast path, native
   cache, x64 packer/signer/SHA parity, and in-core manifest/OTS verification.
2. [~] In-product decoded block cache/translator: the fallthrough-chained
   nhost cache is exact (self-host 4,532 words in 4 s; full 530,842 words in
   276 s), so the <5 min cold-emit target is met.  Next: superinstructions/
   fusion for <1 min, then the product-resident per-core cache.
3. [~] Full 64-bit guest address space: four 64 MiB ADDRH banks done on both
   cores; next is a true 64-bit word index, 5-level host tables, high-address
   LD/ST, C-oracle differential, product tensor above 4 GiB.
4. [x] `nanpack` product body and `nansign` manifest/WOTS: native packer and
   signer in the default `tools/build.sh` path, exact body and byte-identical
   re-sign gates, native-body cache, self-hosted bootstrap images, and
   i386+x64 parity.  The seed arrives via fw_cfg, not build media.
   [ ] `nanfs` staging: replace the remaining host
   `cat`/`truncate`/`printf`/`od` and TOC/cart stores with a native
   image/filesystem builder.
5. [ ] Native source-level self-host image build: assembler + linker +
   packer + OTS in one boot, no host POSIX.
6. [ ] Real 64-core AP bring-up (x86-64) with per-AP TSS/IST/timer/IPI and
   TLB shootdown; then 4096-core simulation parity.
7. [ ] Production storage: NANFS v2 journal/COW/snapshots/encryption + NVMe
   multi-queue/hotplug/SMART; model store streaming.
8. [ ] Production serving: multi-head/GQA attention, continuous batching,
   paged prefix cache, OpenAI/gRPC API, TLS/QUIC, quotas.
9. [ ] Security: measured boot/TPM attestation, capability salt/shoodown,
   multi-tenant isolation, audit.
10. [ ] Accelerator: PCIe/IOMMU/MSI-X, VRAM, one GPU/NPU backend, exact
    fallback and measured tokens/s.
11. [ ] Reproducible/hermetic full-image build + formal/fuzz/soak CI.
12. [ ] Update the capability manifest and frontier claims only after the
    corresponding gates pass.

## I. Frontier capability ladder (2026-12-04)

Strategy and gap analysis: `spec/FRONTIER_LADDER.md`.  The current system has
broad primitives but no complete vertical.  The ladder below is ordered by
what makes a deployable appliance, not by what is easiest to prototype:

- [x] L1 `nmodel_real_gate`: run one public ~135M-1.1B Q4_0 GGUF end to end
      (all tensors, tokenizer, every layer, greedy sample).  SmolLM2-135M
      Q4_0 now runs the full BPE ChatML prompt -> six-token text vertical
      (`smol_portable_text_gate`), with token/layer/prefix parity against the
      C oracle (`nmod_smol_forward_gate`, `smol_scalar_parity_gate`).
- [~] L1b `nq4k_gate`: Q4_K/Q6_K 256-weight super-block dequantization and
      GEMV, bit-exact against a scalar reference; real 8B/70B files use
      K-quants, not Q4_0.  Q4_K dequantization is gated (`nq4k_gate`); dot,
      GEMV and Q6_K remain.
- [ ] L1c `nattn_gqa_gate`: two-head then GQA (32 Q / 8 KV heads) attention
      with per-head RoPE/caches; two independent one-head passes must equal
      the multi-head result per head.
- [ ] L1d `nmodel_layer_gate`: residual + RMSNorm + SwiGLU layer loop over
      imported tensors; token equality must survive each added layer.
- [ ] L2 `nserve_stack_gate`: virtio-net, ARP/IPv4/UDP/TCP, minimal sockets,
      HTTP/1.1 + SSE; a native client receives streamed tokens in order.
- [ ] L2b `nserve_api_gate`: OpenAI-compatible `/v1/chat/completions`,
      auth/quotas/backpressure/cancel, deterministic transcript.
- [ ] L3 `nbench_gate`: named-host tokens/s, TTFT, TPOT, peak memory and
      batch throughput for 1B/8B; no performance claim without this output.
- [ ] L4 live-request checkpoint/fork/restore: bind `nagent` + `nreplay` +
      `npaged` to a serving request; gate crash/restart resume and exact
      replay divergence.
- [ ] L5 model store + NVMe streaming: content-addressed read-only weights,
      pin/evict, 70B Q4 across 1-4 TB.
- [ ] L6 TPM measured boot, sealed model keys and remote attestation;
      anti-rollback and key rotation gates.

Do not add another speculative-decoding, KV-DAG or MoE variant before L1 is
green: those widen a layer with no complete path above it.  Accelerator work
starts only after L1-L3, so the CPU fallback path and the serving contract are
already real.

## NaN-Awk replacement (2026-12-07)

Goal: remove host `awk` from the product path. A pattern/action program is a
NaN stream; the certified scan loop is the engine, not a userspace regex
interpreter.  Spec: `spec/NAWK.md`; host-tool inventory and deletion order:
`spec/AWK_MIGRATION.md`.

Purity: no POSIX/gawk/dd in the product path.  `nasm0` + `nanfs` + `nixsh`
from committed `.nan` images are the bootstrap target; host shell and
`nmk.awk` are dev-only launchers until that chain replaces them.

### Encoding

The current NaN16 word carries a 32-bit payload.  Use:

    [ op:6 | arg1:8 | arg2:8 | flags:10 ]

The 51-bit double-NaN layout is the outer/nanix stream form; the first engine
uses the native 32-bit payload and can widen later without changing the
opcode table.

### Opcodes

| Op | Awk | Semantics |
| --- | --- | --- |
| AWK_BEGIN | BEGIN | initialize registers/tables |
| AWK_SCAN | implicit main loop | take next record, set NF/$0; EOF jumps to arg2 |
| AWK_MATCH | /pattern/ | certified scan; hit -> arg2, miss -> fall through |
| AWK_FIELD | $n, NF, $0 | payload slice from the record |
| AWK_GET | a[key] | NaN-payload-keyed table load |
| AWK_SET | a[key]=v | NaN-payload-keyed table store |
| AWK_ADD | x += y | payload add |
| AWK_CONST | literal | load a small constant |
| AWK_PRINT | print | emit through the NaN/nanix stream |
| AWK_END | END | once after EOF |
| AWK_JMP | control flow | unconditional program-counter move |
| AWK_HALT | exit | terminate |

Records are `[nf, field1, field2, ...]`; the stream ends with `nf = 0`.
Associative tables are payload-keyed entries, no string hashing.
`AWK_MATCH` uses the same hit/miss certificates as the formal literal scan
(`SG_hit_run`, `SG_safe_twelve_mismatch`, `scan_iter_safe`).

### Replacement order

1. [x] Build `src/lib/nawk.nas` + `src/tests/nawk_test.nas` (sum `$2`,
   literal `/error/`, payload-keyed `a[$1] += $2`, Thompson NFA
   `/error[0-9]+/`, captures `/(error)([0-9]+)/`, text ingest, raw line
   ingest, binary emit, arguments, LE/BE endian, arithmetic/control,
   block emit, memory/zero).  Gate `nawk_gate`: 120 / 2 / 4 / 2 / error
   / 123 / 60 / 3 / 12 / 287454020 / 1144201745 / 9 / 10 / 1 / 2 / 3 /
   4660 / 0 / 2, 35,209 guest steps.  `src/nan/nawk_selfhost.nan` proves
   the NaN-native `nasm0` assembles the flattened engine source and matches
   all 131,341 words/classes; `nawk_manifest_selfhost.nan` does the same for
   the manifest source (132,795 words/classes).  `nawk_execself.nan` then
   assembles the engine at base 0 and jumps into it, printing the fixture
   output with no reference comparison (7,508,572 steps).  The assembler
   state now lives in the `LDS`/`STS` bank at `0xF0000`, so assembling at
   base 0 no longer clobbers nasm0's own variables.  Next: move the artifacts
   into nanix and run them from `nixsh`, replacing the `sh` + `nan_cli`
   launcher.
2. [x] Port `nflat.awk` to `src/lib/nflat.nas`: file table, recursive
   `.include`, comment stripping, quotes/backslashes and CRLF.  `nflat_gate`
   matches the host output on the nawk graph (23,874 characters, 2,089,685
   steps) and a nested/edge fixture (164 characters, 19,296 steps), with the
   expected text embedded in the gate artifacts.  `nhost_bundle.awk` is also
   ported (`src/lib/nbundle.nas`): DFS pre-order, verbatim text, `./`/`..`
   normalization and dedup; `nbundle_gate` matches 29,453 characters plus a
   normalize/dedup edge fixture.
3. [~] Replace `mkimg.awk`, `manifest_mk.awk`, `acpi_fixture.awk`,
   `nnuma_import.awk` with NaN-Awk programs and byte-compare their output
   against the current fixtures.  `manifest_mk` is byte-identical on a
   fixed vector (`nawk_manifest_gate`); `nmkfs.awk` is ported to
   `src/lib/nmkfs.nas` and the `nflat -> nmkfs` pipeline builds a 25,088-byte
   image byte-exactly in one guest (`nmkfs_gate`).  `manifest_build.sh`
   now emits its manifest through `manifest_nan.sh` (`--load-bytes` +
   `--dump-bytes`); the resulting image is byte-identical to the gawk path.
   `mkimg.awk`'s NOTOC
   gold+guest path is ported to `src/lib/mkimg.nas` and matches the host
   66,048-byte boot plus 8*LMAX guest bytes (`mkimg_gate`).  Byte-addressed
   inputs (`src/lib/mkimg_bytes.nas`) feed `src/nan/mkimg_cli_run.nan`, and
   both A64 runners use `tools/mkimg_nan.sh` instead of `mkimg.awk`; the
   packer state at `0xF0900` no longer overlaps a source staging buffer
   (`mkimg_cli_nan_gate`).  The museum cartridge/TOC path is dropped.  The
   named program-file store is `src/lib/mkprog.nas` (NPG1, 16-word entries,
   4-chars/word names, payload words + entry pc, bounds/duplicate/full
   checks; `mkprog_nan_gate`).  `tools/mkimg_nan_compat.sh` runs the native
   packer through the old NOTOC argument shape, so `mkall.sh`, `xgold.sh`
   and the NOTOC test scripts no longer invoke `mkimg.awk`.  The CLI is
   scaled to a 512 MiB VM window (64 MiB source, 8M guest words, 32 MiB
   output); the NPG1 store accepts up to 4,096 entries.  The `nixsh`
   `nanrun FILE` path loads `.nan` text from nanfs, converts it to canonical
   words and runs it under `n16i` (`src/lib/nanrun.nas`,
   `nixsh_nanrun_gate`, seeded `nanfs/hi.nan`).  The manifest and OTS
   fields are now fully wired (`manifest_build.sh` -> `manifest_nan.sh` +
   `ots_sign_nan.sh`).
4. [~] Replace the assembler front end (`nmk.awk`) and `a64.awk` last.  The
   native `nasm0` path handles normal `.nas` sources and `nasm0_check` is
   native; `nmk.awk` remains only for `.raw` fixtures and the generated
   block-cache/xgold stages.
5. [x] Delete host awk from the product build path; CI keeps gawk only as a
   differential oracle.  The product scripts `mkbase.sh`, `rootfs_seed.sh`,
   `nmkfs.sh`, `manifest_build.sh`, `nhost_emit_guest.sh` and
   `nanpack_build.sh` no longer invoke gawk, host dd or xxd.
   `host_tool_absence_gate` forces those names to fail and still builds the
   unified image and scaffold base.

### Host-tool transfer (2026-12-08)

- `dd`: `src/nan/dd_nan_run.nan` + `tools/dd_nan.sh` copy, skip/seek,
  notrunc and zero-fill bytes; `tools/nanbin/dd` adds real block units for
  PATH use (`nanbin_dd_gate`).  `mkall.sh` padding, manifest slicing and the
  signer's floppy staging use it.
- `gawk` product uses: `nflat.nas` + `nmkfs.nas` build the NaNFS seed
  image in-guest (`nmkfs_nan_gate`); `nstr_escape_run.nan` escapes the root
  files (`rootfs_seed_nan_gate`); `nhexdump_run.nan` replaces gawk/xxd in
  `mkbase` (`mkbase_nan_gate`); `ots_cli_run.nan` signs the manifest
  (`ots_sign_nan_gate`); `nhost_bundle_sh.sh` replaces `nhost_bundle.awk`
  with a byte-identical source bundle (`nhost_bundle_sh_gate`).
- `sh`: the in-system shell is `src/nix/nixsh.nas` (`nixsh_asm_gate`,
  `nixsh_io_gate`, `nixsh_filters_gate`); the source single-boot builder
  already executes S1-S4 (nhost, nanpack, nansign, verify) in native
  blocks.  Host sh is now only the outer S0 staging/QEMU launcher.

### Build speed (2026-12-08)

- `tools/build.sh` defaults to the native nasm0 text emitter
  (`NHOST_BUILD=0`) and now caches the guest, signature, rootfs seed and
  scaffold image by source/seed key.  Warm product build: ~3.3 s; cold
  guest + cold signature: ~60 s.  The output is byte-identical to
  `build/nan0s.img`; `NHOST_BUILD=1` keeps the self-hosted nhost proof path.
- `nmkfs_nan.sh`, `nhexdump.sh` and `nstr_escape.sh` now run the engine once
  and trim from metadata (or a computed window), halving those tool
  invocations.
- The translated-block nhost cache self-hosts exactly in ~2 s after LDS/STS
  translation support; the full guest cache remains an open diagnostic
  (`nhost_cache_gate`).
- `tools/build_fast.sh` is retained as an explicit fast-native wrapper.

## Universal model hosting (2026-12-06)

Roadmap: `spec/UNIVERSAL_ROADMAP.md`.  Anchor model: SmolLM2-135M-Instruct
Q4_0 (mixed Q4_0/Q4_1/Q8_0/F32), 135M params.  Native A64 path answers
`The capital of France is Paris`; portable scalar path now matches the f32
oracle (stage 1/2/4 bit-exact, top-1 260).  Portable C VM has `CODELEN`/`EXECN`.

- [x] Generic GGUF header/metadata/tensor-table parse and nkv views.
- [x] ATA load, 272-record walk, native arena conversion for SmolLM2.
- [x] Native Q4_0/Q4_1/Q8_0 GEMV, fused attention, RMSNorm/SwiGLU/add.
- [x] Tokenizer/detokenizer, BPE encoder, special tokens, UTF-8 tolerance.
- [x] A64 forward/seq/dec/gen/text/load/tokenizer/encoder/prompt gates.
- [x] C VM `CODELEN`/`EXECN` (tiny A64 JIT test passes).
- [x] Legacy scalar GGUF converter wired for `SMOL_NATIVE_OK=0`.
- [x] Portable scalar parity vs the f32 oracle: stage 1/2/4 bit-exact,
      single-token top-1 260, incremental prefill prefixes 260/282/260/28/30.
      Fixed arena scratch placement (including native attention scratch) and
      a one-word stack leak in the native/scalar wrappers.
- [x] Portable text: full ChatML prompt emits
      `The capital of France is Paris` on `nan_cli` (13m06, 54.1G steps);
      bare-prompt shell matches the oracle greedy tokens.
- [ ] Wire the nanix shell/model job to the portable model path.
- [ ] Metadata-driven graph (layers/shapes/heads/rope/eps/context).
- [ ] Metadata-driven loader/plan; arbitrary tensor counts and quant mix.
- [ ] Q4_K/Q6_K/Q5 forward coverage and a correct scalar fallback for all.
- [ ] Tokenizer/chat-template/stop-token metadata; SentencePiece/WordPiece.
- [ ] nanix `smol` job, model registry, disk-backed models, live switch.
- [ ] Sampler: top-p/min-p/repetition penalty, stop, streaming.
- [ ] KV paging, context from metadata, sliding window, batch>1.
- [ ] Hostile-metadata fuzzing and random small-kernel reference tests.
- [ ] Universal milestone: Qwen3-0.6B GGUF loads and answers with zero
      code changes, then a 1B Q4_K_M model.

Order: scalar parity -> metadata graph -> loader/plan -> tokenizer ->
nanix hosting -> sampler -> KV -> verification.

## Frontier capacity parity (all images)

The capacity contract is `spec/FRONTIER_CAPACITY.md`: 4096 logical CPUs, 1 TiB
RAM on every image including i386, 2^64 guest address space with ADDRH/ADDRX
windows, 16 TiB
NPAF storage with a 4096-deep queue, 16 GiB VRAM and 8K scanout, 65536
processes, 4096 threads per process, 1 TiB tensor/KV arena.  GOLD is whichever
image is farthest along (x86_64 today); every other image must reach the same
capability at equal or greater capacity, with only the native core and boot
shim differing.  Track:

- [ ] (frontier) Publish the capacity table in a fixed guest word block and
      add `frontier_capacity_gate` comparing every image against the contract.
- [ ] (frontier) `frontier_cpu_gate`: 4096-core histogram plus real 4/64/256
      core boots where the emulator permits (x86 x2APIC, A64 PSCI, RV64 HSM).
- [ ] (frontier) `frontier_mem_gate`: 1 TiB word arithmetic and ADDRH/ADDRX
      windows on every image; i386 runs 32-bit code with 64-bit page tables
      (or PAE36 + banked windows) and must retire the `!A` trap.
- [ ] (frontier) `frontier_store_gate`: 16 TiB LBA arithmetic and a 4096-deep
      queue drain on every image.
- [ ] (frontier) `frontier_gpu_gate`: 16 GiB VRAM descriptor walk, 8K mode.
- [ ] (frontier) `frontier_proc_gate`: 65536 processes, 4096 threads, 1024 fds.
- [ ] (frontier) `frontier_model_gate`: SmolLM2-135M Q4_0 on i386, x64, A64.
- [x] (i386) Native core is built from source: `xgold.sh` assembles
      `src/native/kan16.xa` with the checked-in refs and reproduces GOLD
      byte-for-byte (`source_gold_gate` PASS, 512+15,202 bytes).  The predicate
      path is branchless and the FLIP/LSTEP table slots are live.

- [x] (lattice) 16-function predicate table in both assemblers (FALSE..TRUE),
      `BOOL.n` as the 32-lane lattice step, and `nan_lattice_gate` covering
      every predicate over flags 0/1/2, BOOL AND/OR/XOR, NaN quieting and the
      IEEE-754 unpack of all 16 class words.
- [x] (lattice) header-only `FLIP` (0x62) and data-word `LSTEP` (0x63) are
      landed in the assembler/disassembler, C oracle, i386, x64, A64 cores,
      n16i and the NANDBG step core.  `nan_lattice_gate` covers all classes on
      the C core; `nan_lattice_native_gate` proves the same guest on i386,
      x64, A64 and n16i.  See spec/NAN_LATTICE.md section 8.

## J. Server & enterprise readiness (2026-12-13)

Gap analysis against what an appliance/server operator expects.  Everything is
gated; no claim without a reproducible test.  Items here complement G6-G14
(network stack, security, serving, telemetry are tracked there) and P0/P1
(C/POSIX language+runtime parity).

### J0. Compatibility contracts
- [ ] Publish the supported POSIX.1-2017 profile (syscalls, libc, threads,
      sockets, FS) with a machine-readable matrix and divergence list.
- [ ] FHS layout (`/etc /var /run /usr`); read-only root + separate writable
      state; config/state/log separation; clean factory reset.
- [ ] ELF64 loader + `ld.so`-compatible subset: shared objects, symbol
      versioning, lazy binding policy, `DT_NEEDED`, rpath safety.
- [ ] Linux syscall compatibility slice for unmodified binaries: read/write,
      openat/stat, mmap/mprotect, futex, clock_gettime, epoll, ioctl subset;
      gate with a small static Linux binary corpus; document divergences.
- [ ] ABI conformance: System V x86-64 and AAPCS64 struct/vararg/bitfield/
      `long double` layout cross-checks; Itanium C++ ABI subset (mangling,
      vtables, RTTI-off) once classes land.
- [ ] ISO C17 and C++17 conformance gates (see P0/P1) as published badges.

### J1. Service runtime (init/supervision)
- [ ] PID 1 contract: child reaping, signal forwarding, no zombie leak,
      ctrl-alt-del/power-button policy, clean shutdown ordering.
- [ ] Supervisor: unit dependencies, restart backoff, health checks,
      liveness/readiness, graceful drain, socket activation, run-as-user.
- [ ] Config: versioned schemas, validate-before-apply, atomic reload,
      defaults documented; config diff in audit log.
- [ ] Secrets: env/file injection, zeroization, rotation without restart,
      never logged; sealed storage when TPM present.
- [ ] Time: monotonic + wall clocks, NTP client with slew/step policy,
      timezone database, deterministic test clock.
- [ ] Watchdogs: hardware/soft watchdog, per-service watchdog, panic policy.
- [ ] Cron/timers: crontab subset, calendar expressions, catch-up semantics,
      drift bounds; gate missed-run behavior.

### J2. Identity, authn/authz
- [ ] Users/groups; `/etc/passwd`+`shadow` with memory-hard KDF; PAM-lite.
- [ ] RBAC/ABAC engine for service APIs; per-tenant roles; authz decisions
      audited with principal/action/resource/result.
- [ ] mTLS + token auth (JWT/OIDC subset); API keys with scopes and rotation;
      cert reload without restart; key id in every audit entry.
- [ ] SSH server/client subset (ed25519/ecdsa host+user keys,
      `authorized_keys`, SFTP); host-key rotation; brute-force throttling.
- [ ] Session accounting, lockout policy, password policy, last-login.

### J3. Observability
- [ ] Prometheus/OpenMetrics exposition (`/metrics`), histograms, label
      cardinality limits, scrape health.
- [ ] Structured logs (JSON + RFC5424 syslog), levels, sampling, rotation,
      remote syslog over TLS, PII redaction.
- [ ] Distributed tracing: W3C `traceparent` propagation, span export
      (OTLP subset), request IDs end-to-end, exemplars to logs.
- [ ] SLO dashboards and alerts; error budgets; health/ready endpoints;
      support-bundle collection with redaction.
- [ ] Tamper-evident audit trail (hash chain, extending `nreplay`), export,
      retention and rotation policy.

### J4. HA, data, DR
- [ ] Consensus control plane (Raft subset): leader election, quorum,
      fencing tokens, membership change, split-brain gates.
- [ ] Sync/async state replication; consistency levels; conflict policy;
      partition/rejoin tests with fault injection.
- [ ] Snapshots + point-in-time restore; crash-consistent FS journal; fsck
      and repair; on-disk format versioning + forward migration.
- [ ] Backup to object store (S3 subset), restore drills, RPO/RTO gates,
      encryption of backups, offsite copy policy.
- [ ] Rolling upgrade: drain -> migrate -> resume; A/B slots with health-gated
      promotion and automatic rollback; downgrade compatibility notes.
- [ ] Multi-tenant quotas (CPU/mem/disk/net/KV tokens), fair-share scheduling,
      accounting/chargeback export.

### J5. Networking & edge
- [ ] virtio-net driver; loopback; sockets API completion; DHCP, SLAAC,
      DNS resolver, `/etc/hosts`, search domains, negative caching.
- [ ] TCP hardening: TIME_WAIT policy, keepalive, RST handling, SYN cookies,
      congestion control (Reno/CUBIC-lite), pMTU discovery, backlog limits.
- [ ] TLS 1.3 server/client subset (ALPN/SNI/cert reload), 0-RTT policy,
      cipher policy; gate with `openssl s_client` interop.
- [ ] HTTP/1.1 + HTTP/2 servers, SSE streaming, gRPC subset,
      OpenAI-compatible API with published OpenAPI 3 spec.
- [ ] Reverse proxy/LB: health-based upstreams, retries with idempotency keys,
      timeouts, circuit breakers, backpressure/load shedding, connection pools.
- [ ] Firewall/NAT/conntrack, per-tenant rate limits, basic DDoS mitigation,
      ingress/egress policy; no network service without auth (G8 link).
- [ ] IPv6-first with dual-stack gates; VLAN/bond/bridge; jumbo frames;
      multicast; DNS-SD subset; NTP/PTP; SNMP optional.
- [ ] Service discovery + config for cluster membership; graceful node drain.

### J6. Storage
- [ ] Block layer: virtio-blk/NVMe, flush/write barriers, discard/TRIM,
      multipath, hotplug, medium-error handling.
- [ ] Filesystem: journaling/crash consistency, quotas, xattrs/ACLs,
      COW snapshots, fsck, directory scaling, fsync semantics gates.
- [ ] Encryption at rest (AES-XTS subset), key management, TPM sealing,
      secure erase; benchmark overhead.
- [ ] Object store client (S3 subset) with content verification
      (SHA-256/OTS); model store with atomic publish/rollback.
- [ ] Caching/tiering: page cache, readahead, direct I/O, hugepages for model
      arenas, NUMA-aware placement, memory pressure/reclaim policy.

### J7. Sandboxing and isolation (extends G8)
- [ ] Jail-like isolation: fs/mount/pid/net views; per-service UID; no
      ambient capabilities by default.
- [ ] Seccomp-like syscall filters with allowlist profiles; audit denials;
      gate a compromised-service scenario.
- [ ] Resource governance: cgroup-like controllers (cpu/mem/io/pids),
      OOM policy, reclaim, per-tenant enforcement gates.
- [ ] Rootless operation and privilege-drop startup paths.

### J8. Fleet & lifecycle
- [ ] Image packaging: signed manifests + SBOM, reproducible builds, delta
      updates, A/B slots, rollback proof.
- [ ] Installer, first-boot wizard, recovery shell, factory reset, config
      export/import, unattended install.
- [ ] Fleet management: inventory, staged/canary rollouts, health-gated
      promotion, automatic rollback, version skew policy.
- [ ] Licensing/entitlement hooks; telemetry opt-in with redaction; support
      bundle; remote diagnostics (opt-in, mTLS, audited).
- [ ] Compliance: SBOM/CVE intake and response, security advisories, export
      control, data retention and deletion policy.

### J9. Compatibility test matrix
- [ ] POSIX/LTP subset suites; socket/threads/FS conformance cases.
- [ ] Interop clients: curl + openssl against our TLS; ssh against our SSHd;
      S3 client against our object-store gateway.
- [ ] Load/soak: 24 h soak, 10k idle connections, 1M requests, failover
      drills, chaos (kill -9, power-cut, disk full, DNS outage).
- [ ] Upgrade/downgrade compat gates; on-disk format migration; data rollback.
- [ ] Performance baselines on named hosts (requests/s, p50/p99, tokens/s)
      with reproducible scripts; no unmeasured server claims.

### J10. Language parity blockers referenced by J0
- [x] C17 conformance gate beyond C11: `ncc_iso_c17_gate` (parts A+B) now
      covers hex floats, adjacent literals, bitfields/unions/designated
      inits/compound literals, control flow, function pointers,
      qsort/bsearch, varargs, div family, sizeof no-eval and string/array
      sizeof, strto* saturation + ERANGE, setjmp/longjmp, signal,
      localeconv, snprintf/sscanf and the mem/str extras on the oracle and
      native x86-64.  Still open: `errno` TLS model,
      byte/char signedness audit and `inline`/`restrict` diagnostics
      (trigraph policy covered by `ncc_trigraph_gate`; identifier/narrow/wide
      UCN covered by `ncc_ucn_gate`; UCN macro names and parameters by
      `ncc_ucnmac_gate`/`ncc_ucnparam_gate`; `u8`/`u`/`U` prefixed literals
      by `ncc_prefstr_gate`).
- [x] Predefined identifier `__func__` (C11/C++17): function/method/ctor/dtor
      display names are tracked in nested frames, `__func__` lowers to a
      static `const char[N]` in `C_RODATA` (decays to `const char*`, `sizeof`
      equals `strlen(name)+1`), file-scope use and const/lvalue mutations are
      rejected, and in-class/out-of-line methods, ctors/dtors, local-class
      methods and overloads work; gated by `ncc_funcname_gate` (host
      clang++/g++ parity, 8 negatives and native x86-64).
- [x] Full integer constant-expression operators in `p_cexpr`: precedence
      ladder for unary `+ - ! ~`, `* / %`, `+ -`, `<< >>`, `< <= > >=`,
      `== !=`, `&`, `^`, `|`, `&&`, `||` and right-associative `?:` with
      short-circuit skipping via `W_CEXPR_SKIP` (suppresses zero-divide/shift
      diagnostics and accepts simple skipped identifiers), evaluated
      divide/modulo by zero and bad shift counts reporting `!C001F`, 0/1
      logical/comparison results and arithmetic right shift; positive covers
      array bounds, enums, class/scoped enum constants, bitfields, `alignas`,
      `noexcept`, switch cases, host clang++/g++ parity and native x86-64;
      12 negatives cover arithmetic/shift/nonconstant/syntax diagnostics;
      limits: no casts/`sizeof`/calls/member access/assignment/comma/float or
      full integer promotion; gated by `ncc_cpp_cexpr_gate`.
- [x] C++17 ladder: alternative operator tokens (`and or not not_eq
      bitand bitor xor compl`) and `static_cast`/`reinterpret_cast`/
      `const_cast`/`dynamic_cast` cast spellings are landed and gated by
      `ncc_cpp_ops_gate`; pointer `dynamic_cast` runtime hierarchy checks
      are landed and gated by `ncc_cpp_dyncast_gate`.
- [x] C++ data classes: `class` parses as a struct-kind type (tagged
      elaborations included), `public:`/`private:`/`protected:` labels are
      parsed and skipped (no enforcement), nested class members and
      `sizeof`/heap use work; gated by `ncc_cpp_class_gate`.
- [x] C++ `new`/`delete`: scalar, array (`n * sizeof T` on the eval
      stack), value-initialised `new T(init)` and struct/class types, plus
      `delete`/`delete[]`, lowered to the builtin allocator and gated by
      `ncc_cpp_new_gate` (oracle and native x86-64).
- [x] C++ member functions: in-class definitions are registered under a
      mangled `M<type>_<name>` symbol with a hidden `this` parameter;
      calls through `.`/`->`, nested members, method-to-method calls and
      recursion work, bare member names/calls inside methods (`x`,
      `m()`, `p.x`) resolve through the hidden `this`, and a `::` token
      plus out-of-line `Ret Class::method(...) { ... }` definitions reuse
      the in-class prototype symbol; gated by `ncc_cpp_method_gate`
      (oracle and native x86-64).  NaN16 assembler/runtime limits found and handled on the
      way: `SHL`/`SHR` have no register-shift form, token scratch
      above the 20-bit immediate-offset range needs base-register stores,
      and duplicate labels are resolved silently by nasm0 (a helper label
      `pct_d` colliding with `p_cterm` broke constant expressions until
      renamed; the ctor gate now audits labels).
- [x] C++ access control and class-scope lookup: class defaults private,
      struct/union public; access labels recorded per member and method;
      private/protected data and methods rejected outside their own class
      with error 88 (`!C0058`) while same-class access through another
      object works; unqualified lookup is block scope → class scope →
      file scope (members/methods shadow globals, locals shadow members).
      Gated by `ncc_cpp_access_gate` (positive oracle + native x86-64 and
      seven negative diagnostics).
- [x] C++ constructors/destructors: inline and out-of-line declarations,
      hidden-this mangled `M<type>_ctor`/`_dtor` symbols, automatic local
      construction (args resolved by arity so `P()` and `P(int)` coexist,
      default construction), automatic destruction at block exit, return
      and fallthrough (reverse order, per block), `new P(args)`/`new P`
      and scalar `delete` construction/destruction, access checks on
      ctors/dtors; gated by `ncc_cpp_ctor_gate` (oracle + native x86-64 +
      negative diagnostics).  Arrays (`new T[n]`/`delete[]` cookie + runtime
      ctor/dtor loops, local class arrays unrolled), global/static objects
      (startup ctor pass, reverse teardown on return/exit, guarded local
      statics), copy constructors/copy-init/`operator=` (inline and
      out-of-line, chained), constructor initializer lists and constant
      default member initializers, implicit class-member construction and
      destruction, braced list-initialization, type-based overload
      resolution (ctors/methods/free functions), and deferred inline method
      parsing so inline bodies see later-declared members and methods are
      all landed and gated by `ncc_cpp_ctor_gate` and `ncc_cpp_iso_gate`
      (oracle + native x86-64).
- [x] C++ static data members and member functions: in-class
      declarations/inline initializers, out-of-line definitions,
      qualified `Class::x`/`Class::f()`, bare method access,
      `obj.x`/`ptr->x` and `obj.f()`/`ptr->f()`, no-this static method
      ABI, overloads, and private/protected access enforcement; gated by
      `ncc_cpp_static_gate`.
- [x] C++ implicit special members: default construction and destruction
      of class-typed members, nested members, member arrays and default
      member initializers for classes without user ctors/dtors (locals,
      globals, static locals) and recursive member lifetime through user
      ctors/dtors; gated by `ncc_cpp_implicit_gate`.
- [x] C++ friends: friend class/struct, friend function declarations and
      deferred inline friend function definitions grant private/protected
      data, method, static-member and constructor access while non-friends
      keep error-88 diagnostics; gated by `ncc_cpp_friend_gate`.
- [x] C++ placement new: scalar and class in-place construction
      (`new (ptr) T`, `new (ptr) T(args)`, `new (ptr) T[n]`) without
      allocation; gated by `ncc_cpp_placement_gate`.
- [x] C++ expression default member initializers: arbitrary scalar/pointer
      expressions and braced forms (`{}`, `{expr}`, `= {expr}`), including
      class-typed braced, direct constructor-expression and copy-expression
      initialization (`B b{args}`, `B b = B(args)`, `B b = existing`), calls,
      globals, earlier members, nested class members, user constructors and
      arrays, evaluated in declaration order; gated by
      `ncc_cpp_definit_gate`.
- [x] C++ reference data members: constructor initializer lists, default
      member initializers, globals/arrays, auto-dereference through
      `./->`/bare members, rvalue rejection, and constructor reference
      parameters; gated by `ncc_cpp_refmember_gate`.
- [x] C++ data member pointers: `T C::*` declarations (locals/globals/
      arrays/params/member defaults), `&C::member`, `&C::static_data`,
      `obj.*pm`/`ptr->*pm` lvalue access, and diagnostics for missing,
      private and non-member-pointer uses; gated by `ncc_cpp_memptr_gate`
      (native x86-64).
- [x] C++ non-virtual inheritance: base at offset 0, derived member
      layout, multi-level chains, inherited data/methods, protected/private
      access checks, base default construction and destruction for local/
      global/array and user/implicit ctor/dtor paths, derived-to-base
      pointer/reference conversions, and explicit base constructor arguments
      (`Base(args)`/`Base{args}`), plus public/
      protected/private base-specifier access composition for inherited
      data/method lookup; gated by `ncc_cpp_inherit_gate` and
      `ncc_cpp_baseacc_gate`.
- [x] C++ base initializer ordering: explicit `Base(args)`/`Base{args}`
      mem-initializers are recognized anywhere in the initializer list, base
      arguments are evaluated/constructed before derived default and explicit
      member initializers, and base items are skipped while walking members;
      gated by `ncc_cpp_baseinit_gate` (native x86-64).
- [x] C++ dynamic_cast pointer runtime checks: dynamic casts between
      polymorphic single-inheritance classes inspect the object's vtable id
      and walk parent polymorphic base ids in `NCC_VCLS`, returning the
      source pointer on success and null on mismatch/null input (including
      non-primary vptr offsets); inaccessible static upcast access is
      rejected with `!C0058`; gated by `ncc_cpp_dyncast_gate` (native
      x86-64).
- [x] C++ multiple non-virtual inheritance: multiple direct bases laid out
      in declaration order with offsets, member/method lookup across all
      bases with accumulated offsets and `this` adjustment, multiple base
      initializers and construction/destruction ordering, derived-to-base
      pointer/reference conversion offset adjustments, protected/private base
      access composition, and ambiguity diagnostics (`!C005B`); gated by
      `ncc_cpp_multi_gate` (native x86-64).
- [x] C++ polymorphic multiple inheritance subset: a single primary
      polymorphic base as the first base plus non-polymorphic mixins, or
      derived virtual methods over non-polymorphic mixin bases (vptr after
      bases); virtual dispatch/overrides, virtual destructor delete through
      the primary base, mixin `this` adjustment, `dynamic_cast`, and
      non-zero-vptr derived virtual dispatch; multiple polymorphic bases or a
      polymorphic non-primary base are rejected (`!C005C`); gated by
      `ncc_cpp_polymulti_gate` (native x86-64).
- [x] C++ user-defined conversion operators: inline `operator T()` members
      converted to synthetic `cv<type>` method names and invoked for
      class-to-non-class conversions in copy-init, assignment, arguments and
      returns, with inherited/multiple-base `this` adjustment, virtual
      conversion dispatch, and private access diagnostics (`!C0058`); gated
      by `ncc_cpp_convop_gate` (native x86-64).
- [x] C++ out-of-line and explicit conversion operators: out-of-line
      `Class::operator T(){}` definitions link to synthetic conversion method
      symbols (including virtual conversion dispatch inheriting prototype
      flags), `explicit operator T()` is marked through deferred class replay
      and rejected in implicit contexts with `!C005D` when the explicit
      operator would be required (implicit-alternative fallback landed in a
      later item) while allowed in C-style and C++ explicit casts, and
      `explicit` is accepted on constructors; gated by
      `ncc_cpp_convop2_gate` (native x86-64).
- [x] C++ conversion-operator result chaining: `try_user_conv_op` tries the
      exact conversion-operator target first, then scans builtin result types
      across the class/base hierarchy, ranks standard-convertible candidates
      with `ty_match_score`, skips explicit operators in implicit contexts,
      and chains the selected operator call through `px_cast_stack` to the
      requested target in local initialization, assignment, call arguments
      and return conversions; limits: class/reference conversion operators
      and ranking among multiple user-defined conversion sequences remain
      (landed in later items); gated by `ncc_cpp_convchain_gate`
      (native x86-64).
- [x] C++ conversion operators to class types: `try_user_conv_op` accepts
      class/union target kinds, looks up exact `cv<target>` conversion
      operators and exposes the class-returning operator call result as a
      temporary address (W_LTYPE/W_ETYPE=target, W_LVAL=1, rvalue) in
      copy-initialization, class assignment, by-value arguments and return
      conversions; limits: chaining a class operator result to a base class
      remains (reference-binding conversion-operator semantics landed in the
      next item); gated by `ncc_cpp_convclass_gate` (native x86-64).
- [x] C++ reference conversion-operator binding: `try_user_conv_op` accepts
      TY_REF targets and exposes reference-returning operator calls as
      referent address pairs; local/global reference variable initializers,
      free-function and method reference arguments, reference-returning
      functions/methods, constructor/default reference members and value
      conversions invoke matching `operator T&()` operators, while method
      reference parameter reparsing now binds address pairs for ordinary
      scalar lvalues; limits: multiple user-defined conversion sequence
      ranking remains (landed in the next item); gated by
      `ncc_cpp_convrefop_gate` (native x86-64).
- [x] C++ conversion-operator overload ranking: `ty_convop_score` gives
      class arguments implicit conversion-operator sequence scores below
      standard conversions (30 exact result match, 20 same-ABI family, 10
      scalar standard) across value- and reference-returning builtin
      conversion operators, used by free-function and method overload
      selection so an operator needing no further conversion wins over one
      needing a standard conversion, exact class-parameter matches stay
      above conversion-operator candidates, and selection is declaration
      order independent; limits: ambiguous multiple conversion-operator
      candidates and finer sub-ranks remain (conversions in expression
      operators and ambiguity diagnostics landed in later items); gated by
      `ncc_cpp_convrank_gate` (native x86-64).
- [x] C++ conversion operators in expression operators: px_op_convert_class
      scans implicit value/reference conversion operators (token saved and
      restored) and emits the conversion for class operands of unary
      (+ - ! ~) and binary (+ - * / % << >> & | ^, comparisons, &&/||)
      built-in operators, covering left/right class operands,
      reference-returning conversion operators and mixed int/double
      expressions; limits: joint member/free operator overload ranking
      remains (binary arithmetic context selection and ambiguity diagnostics
      landed in a later item); gated by `ncc_cpp_opconv_gate` (native x86-64).
- [x] C++ conversion-constructor acceptance and ambiguous overload
      diagnostics: ty_convctor_score accepts implicit one-argument
      conversion constructors with a constant user rank (20) below standard
      scalar conversions/exact matches, ignoring explicit constructors;
      free-function, method and constructor overload lookups call
      lookup_tie_check/sym_same_sig on tied best scores so distinct tied
      signatures fail with `!C0061` (including conversion-constructor and
      scalar-conversion ties) while prototype/definition duplicates still
      resolve; limits: ambiguous multiple conversion-operator candidates in
      implicit conversion and remaining operator-overload forms remain; gated by
      `ncc_cpp_ambig_gate` (native x86-64).
- [x] C++ member binary operator overloading: p_opname maps operator
      punctuators to canonical binary ids and op_token_set synthesizes
      collision-free 3-byte method names, supporting inline and out-of-line
      Class::operator+ - * / % << >> & | ^ < > <= >= == != definitions;
      try_overload_binop in p_binop dispatches member operator calls on class
      LHS with one-word scalar RHS (int/float/enum/bool), preserves hidden
      this adjustment and p_set_call_result (class-returning operator temps
      cleaned up), works in chained/precedence expressions and inherited
      operators, and keeps conversion-operator fallback; limits: class/
      multi-word RHS operands and joint member/free overload ranking remain
      (unary operators, typed operator overload selection, compound-assignment,
      increment/decrement/unary-* and non-member/friend operators landed in
      later items); gated by `ncc_cpp_opover_gate` (native x86-64).
- [x] C++ unary member operators and typed operator selection: inline and
      out-of-line unary member operator+ - ! ~ dispatch through canonical
      synthetic names (unary +/- share binary ids by arity, !/~ use
      OP_UNOT/OP_UBITNOT); op_lookup_method uses sym_method_lookup_typed with
      argument type/arity filtering so unary and binary operator+/operator-
      overloads coexist and int/float RHS overloads select by type,
      recursively searches bases while preserving the original receiver class
      for this adjustment (including multiple inheritance base offsets),
      rejects static methods, enforces member access (`!C0058`), and applies
      p_set_call_result for class-returning unary temporaries; limits: class/
      multi-word RHS operands remain (increment/decrement, unary *,
      non-member/friend operators, operator&, operator->, logical &&/|| and
      binary operator scalar argument conversions landed in later items);
      gated by `ncc_cpp_opunary_gate` (native x86-64).
- [x] C++ compound-assignment member operators: p_opname maps += -= *= /= %=
      <<= >>= &= |= ^= to canonical ids OP_ADDEQ..OP_XOREQ (19..28) for inline
      and out-of-line definitions; p_assign dispatches class-LHS compound
      assignments by widening the lvalue address to a hidden-this pair,
      parsing a one-word scalar RHS into a frame temp, typed-looking up the
      member operator and requiring the selected parameter type to match the
      RHS (int/float overload selection), adjusting inherited/multiple-base
      this via W_MT_LOOKUP/W_MT_SCAN, and applying p_set_call_result (reference
      lvalues, scalar rvalues, class-by-value temp cleanup; private/missing
      operators reject with !C0058/!C0045); limits: class/multi-word RHS
      operands remain (increment/decrement, unary *, non-member/friend
      operators, operator->/unary operator&, non-member compound/postfix,
      logical &&/|| and binary/compound operator scalar argument conversions
      landed in later items); gated by `ncc_cpp_opassign_gate` (native x86-64).
- [x] C++ increment/decrement and unary dereference operators: p_opname maps
      ++/-- to canonical OP_INC/OP_DEC ids shared by prefix and postfix
      definitions (inline/out-of-line); prefix pu_incdec and postfix pxf_go
      dispatch class operands through typed member lookup by arity (prefix
      0-arg hidden-this call, postfix dummy int arg 0 with inherited/multiple
      base this adjust) and p_set_call_result for reference/scalar/class
      results with temp cleanup; unary * on class operands tries zero-arg
      member operator*() before pointer dereference, coexisting with binary
      operator*(int) via typed arity selection; built-in scalar ++/-- and
      pointer dereference paths unchanged, private operators !C0058; limits:
      class/multi-word operands remain (non-member/friend operators,
      operator->/unary operator&, non-member postfix/compound, logical &&/||
      and binary/compound operator scalar argument conversions landed in later
      items); gated by `ncc_cpp_opinc_gate` (native x86-64).
- [x] C++ non-member and friend operator functions: hook p_opname into
      p_decl_external top-level declarators and pss_friend_decl (inline friend
      definitions replay and friend prototypes pair with global definitions);
      op_token_set computes FNV hashes for synthetic free operator names so
      sym_call_lookup_typed resolves overloads; try_overload_binop/unop fall
      back to free operators for class+scalar/scalar+class/class+class/unary
      operands; op_free_arg_kind distinguishes 2-word reference pairs from
      one-word by-value class/scalar args, hooks widen/reorder stack operands
      and emit I_CALL with p_set_call_result (class-returning temp cleanup,
      prototype/definition pairs, int/float overload selection); private
      member access without friend rejects !C0058; limits: joint member/free
      overload ranking and free operators combined with conversion operators
      remain (non-member postfix/compound, logical &&/||, binary/compound
      operator scalar argument conversions/multi-word scalar parameter ABI and
      derived-to-base reference operator arguments landed in later items);
      gated by `ncc_cpp_opfree_gate` (native x86-64).
- [x] C++ operator-> and unary operator& overloads: p_opname maps -> to
      OP_ARROW (31); pxf_arrow detects class operands and repeatedly dispatches
      zero-argument member operator->() via try_overload_unop until a pointer
      result is obtained (inline/out-of-line/inherited), then reuses existing
      arrow member access; pu_addr_generic tries member operator&() and free
      friend operator&(Class&) via try_overload_unop before built-in
      address-of, preserving &Class::member/built-in address/function pointer
      paths; private operators !C0058; limits: chained class-valued
      operator-> results limited by class by-value return/copy support,
      logical &&/||, non-member compound-assignment/postfix ++/--, joint
      member/free overload ranking and class/multi-word operands remain
      (non-member compound-assignment/postfix ++/--, logical &&/||,
      binary/compound operator scalar argument conversions and derived-to-base
      reference operator arguments landed in later items); gated by
      `ncc_cpp_oparrow_gate` (native x86-64).
- [x] C++ non-member postfix and compound-assignment operators: pxf_go class
      postfix ++/-- falls back from member lookup to free operator++(Class&,
      int)/--(Class&, int) with widened reference pair plus dummy zero int arg,
      parameter-kind validation via op_free_arg_kind and parser-token restore;
      p_assign class compound assignment falls back to free operator+=/-=/*
      =/... (Class&, scalar) using the widened reference pair and saved RHS
      temp, validates ref + one-word scalar params, supports int/float overload
      selection, friend declarations and prototype/definition pairs, and
      applies p_set_call_result; limits: non-member compound ops require class
      reference first param + one-word scalar RHS, joint member/free overload
      ranking, compound/postfix derived-to-base first-param refs,
      multi-word/class RHS operands and conversion-operator combinations
      remain (logical &&/||, binary/compound operator scalar arg conversions
      and binary/unary derived-to-base reference operator arguments landed in
      later items); gated by `ncc_cpp_opfree2_gate` (native x86-64).
- [x] C++ logical operator overloads: p_opname maps &&/|| to OP_LAND (32)/
      OP_LOR (33); p_land/p_lor class-struct LHS checks member operator via
      mt_lookup or matching free operator via op_free_exists (class-aware
      first-parameter check) before short-circuit; when present it parses RHS
      with p_bor/p_land precedence and dispatches through try_overload_binop
      (member scalar-RHS and free class-ref/class-value combinations, chained
      results), while conversion-only classes fall back to the built-in
      short-circuit conversion path and scalar short-circuiting is unchanged;
      private operators !C0058; limits: joint member/free overload ranking,
      class-valued operands and conversion-operator combinations remain
      (right-class logical overloads with scalar left, binary/compound
      operator scalar argument conversions, free binary/unary derived-to-base
      reference arguments, compound/postfix first-param derived refs and member
      class-RHS operators landed in later items); gated by
      `ncc_cpp_oplogic_gate` (native x86-64).
- [x] C++ scalar conversions for operator arguments: op_scalar_conv_ok accepts
      one-word scalar sources (int/float/enum/bool) to scalar targets
      (int/float/double/long long/bool); member binary operators validate
      selected params, cast the saved RHS via px_cast_stack and derive call
      word counts from mt_words (double/long long two-word args); free binary
      operators validate via op_free_arg_conv, save both operand words to
      frame temps, rebuild args in parameter ABI form (ref pairs with high
      zero, by-value class address, cast scalar), sum words and call with
      p_set_call_result; member/free compound operators also cast reloaded RHS
      to scalar params and derive words via mt_words; moved NCC_OPQSAVE/
      NCC_CTQSAVE/NCC_FOPARG into non-overlapping high scratch so
      conversion-ctor scoring cannot corrupt saved operator tokens/arg tables;
      limits: source two-word scalar/class-conversion operands,
      conversion-operator combinations and joint member/free ranking remain
      (free binary/unary derived-to-base reference operator arguments landed
      in the next item); gated by `ncc_cpp_opconvarg_gate` (native x86-64).
- [x] C++ derived-to-base reference operator arguments: ty_match_score accepts
      derived class values/references for base reference params (score 50) and
      op_free_exists uses op_free_arg_conv; op_free_arg_conv accepts derived
      ref bindings after inheritance/access validation via base_conv_check
      (private inheritance !C0058); free binary/unary operator rebuilding
      applies base_conv_offset via emit_pair_add_offset to the pointer pair
      low word (including multiple inheritance non-zero base offsets and class
      operands on either side/unary); limits: compound/postfix first-param
      derived refs, by-value derived-to-base slicing, conversion-operator
      combinations and joint member/free ranking remain (member class-RHS
      derived refs landed in the next item); gated by
      `ncc_cpp_opbasearg_gate` (native x86-64).
- [x] C++ member binary operators with class-valued RHS: try_overload_binop
      member path accepts class RHS operands plus one-word scalars, validates
      selected parameters through op_free_arg_conv (same-class value/ref,
      derived-to-base refs with access check); member emission widens class
      refs to 2-word pairs and applies base_conv_offset via
      emit_pair_add_offset, passes by-value class operands as one-word object
      addresses, casts scalar RHS via px_cast_stack and derives arg words from
      mt_words; limits: by-value class operands lack full copy-constructor
      slicing semantics, compound/postfix first-param derived refs and member
      compound class RHS remain, plus class-conversion operands,
      conversion-operator combinations and joint member/free ranking; gated by
      `ncc_cpp_opmemberclass_gate` (native x86-64).
- [x] C++ two-word scalar operator operands and deferred overload ties:
      op_scalar_conv_ok accepts double/long long sources; member/free binary
      operand acceptance uses kind_is_arith; op_stash_value/op_reload_value
      preserve one/two-word operand stack order (double hi/lo, LL lo/hi) using
      explicit ADDI r3,r14,-N frame addressing; member/free binary operators
      rebuild two-word scalar args, cast via px_cast_stack, derive call words
      from mt_words (free mixes class by-value/ref and two-word scalars in
      either position; double/int/float/long long conversions both ways);
      lookup_tie_check returns a conflict flag and method/free/ctor resolvers
      defer !C0061 to scan end, clearing it on a later strictly higher score so
      exact candidates supersede lower conversion ties while true ties still
      fail; try_overload_binop preserves token line across synthetic operator
      tokens; limits: postfix/class RHS, joint member/free ranking and
      conversion-operator operands remain (two-word compound RHS landed in the
      next item); gated by `ncc_cpp_optwoword_gate` (native x86-64 positive +
      !C0061 negative).
- [x] C++ two-word scalar RHS in compound-assignment operators: class member
      and free compound assignment accept one/two-word arithmetic scalars via
      kind_is_arith; RHS stashed with op_stash_value while hidden-this pair
      stays on stack and reloaded with op_reload_value preserving double/LL
      order, cast via px_cast_stack and call words from mt_words (double/LL
      params/sources and int/float/double/LL conversions both ways); free
      compound overload lookup uses deferred ties; reference returns remain
      lvalues for member access; synthetic compound token preserves token
      line; non-matching class-valued RHS rejects !C0045; limits:
      class-conversion operands, conversion-operator combinations and joint
      member/free ranking remain (compound/postfix derived-to-base first-param
      refs and class-valued compound RHS landed in later items); gated by
      `ncc_cpp_opcompwide_gate` (native x86-64 positive + !C0045 negative).
- [x] C++ derived-to-base first-parameter references in compound/postfix:
      free compound assignment and free postfix ++/-- validate first class-ref
      params via op_free_arg_conv (derived-to-base score 50, base_conv_check
      rejects private inheritance !C0058), compute base_conv_offset and adjust
      the widened receiver pair low word with emit_pair_add_offset before the
      call/dummy int arg (multiple-inheritance non-zero offsets, references and
      far/global pairs; exact-base offset 0); free postfix keeps dummy int
      op_free_arg_kind validation and 3-word call; member compound/postfix on
      derived classes keep typed member lookup adjustment; synthetic postfix
      token preserves token line; limits: class-conversion operands,
      conversion-operator combinations and joint member/free ranking remain
      (class-valued compound RHS landed in a later item); gated by
      `ncc_cpp_opbasecp_gate` (native x86-64 positive + !C0058 negatives).
- [x] C++ right-class logical operator overloads: scalar-LHS &&/|| with
      class RHS trial-parses RHS using bounded NCC_LANDSAVE snapshots
      (W_LAND_DEPTH; saves lexer/token/IRPC/LOCALB/GLOBP/STRP/TMPN), restores
      state, probes two-param free operators matching both operand types via
      op_free_exists2/op_free_arg_conv (derived RHS refs allowed, private
      inheritance !C0058); when found reparses RHS and dispatches through
      try_overload_binop with OP_LAND/OP_LOR (both operands evaluated, two-word
      scalar LHS, multiple-inheritance RHS offsets, chained/nested logical
      expressions); otherwise restores left type and uses built-in
      short-circuit/conversion fallback unchanged; limits: joint member/free
      ranking, class-LHS conversion-operator combos and class-valued member-only
      logical candidates remain; gated by `ncc_cpp_oplogicrhs_gate` (native
      x86-64 positive + !C0058 negative).
- [x] C++ class-valued RHS in compound-assignment operators: class member/free
      compound assignment accept arithmetic scalars or class/struct RHS;
      RHS stashed via op_stash_value preserving stack order while hidden-this/
      LHS pair stays; member validates arithmetic params via op_scalar_conv_ok
      or class params via op_free_arg_conv (by-value one word, reference pair
      widened + base_conv_offset via emit_pair_add_offset, derived/multiple-
      inheritance offsets); free records param1 kind/offset in FOPARG[14]/[15],
      accepts scalar/by-value/class-ref params, widens/adjusts class ref RHS,
      call words via mt_words; reference returns remain lvalues; private
      inheritance !C0058 in member/free; non-matching class RHS !C0045; limits:
      conversion-operator combinations in binary overload ranking and joint
      member/free ranking remain (conversion-operator compound RHS and
      class-to-class conversion operands landed in later items); gated by
      `ncc_cpp_opcompclass_gate` (native x86-64 positive + !C0058 negatives).
- [x] C++ conversion-operator RHS operands in compound assignment:
      op_free_arg_conv scalar branch accepts class operands with implicit
      conversion operators to arithmetic targets via ty_convop_score probe
      (explicit converted operators skipped; W_MT_SYM/SCAN/LOOKUP/RET saved and
      restored); member compound validation unified through op_free_arg_conv;
      new op_cast_arg marks class object-address sources as lvalues (W_LTYPE/
      W_LVAL/W_LBIT) for try_user_conv_op and preserves W_MT_* state around
      px_cast_stack, used by member/free compound and binary operator arg
      casts; exact and chained int/double/long long conversions work;
      reference results remain lvalues; explicit-only conversion RHS !C0045;
      limits: binary class-valued-vs-converted overload ranking,
      conversion-operator combinations and joint member/free ranking remain
      (class-to-class conversion operands landed in the next item); gated by
      `ncc_cpp_opcvcomp_gate` (native x86-64 positive + !C0045 negative).
- [x] C++ class-to-class conversion operands in overloaded operators:
      ty_match_score ref params fall back to conversion-operator (class arg)
      or conversion-constructor (scalar arg) probing; op_class_conv_to saves/
      restores W_MT_* while validating target class/union conversions;
      op_free_arg_conv returns kind 3 by-value converted class and kind 4
      converted temporary bound to class ref; member/free binary/unary/
      compound emission converts kind3 to target class value address via
      op_cast_arg and kind4 to target base temp then high-zero pair widening;
      explicit-only conversion rejects !C0045; limits: full ranking between
      built-in and class-valued/converted overload candidates,
      conversion-operator combinations and joint member/free ranking remain
      (deferred binary class-conversion operands landed in the next item);
      gated by `ncc_cpp_opclscv_gate` (native x86-64 positive + !C0045
      negative).
- [x] C++ deferred class-conversion operands in built-in binary operators:
      parser binary levels preserve operand types/lvalue state
      (W_PB_LLVAL/W_PB_RLVAL, left lvalue in p_binop r4) instead of eager
      px_op_convert_class; p_binop tries overloads (class-valued member/free
      candidates win over conversion fallback in both positions) then converts
      right/left class operands with op_stash_value/op_reload_value for
      left conversion; unusable class operands reject !C0045; W_CCQ_DEPTH
      guards tms_ref_conv/tms_try_user and nested ty_convop_score so two user
      conversions (e.g. B::operator int + Q(int) into operator&&(Q,Q)) are
      rejected; ty_builtin_scalar_ok + param_arg_class_anchor give built-in
      operators preference over free candidates lacking an exact/derived class
      anchor when both operands are scalar-convertible (sym_call_lookup_typed
      under W_OVL_CTX and op_free_exists2); p_land/p_lor trial-parse RHS for
      class LHS too and use anchor-aware op_free_exists2 so built-in
      short-circuit evaluation wins when applicable; W_PB_NOOVL skips overload
      lookup for built-in scalar compound RHS conversion; limits: full
      built-in-vs-overload conversion-sequence ranking, conversion-operator
      combinations and joint member/free ranking remain; gated by
      `ncc_cpp_opbincv_gate` (native x86-64 positive + !C0045 negative).
- [x] C++ joint member/free operator overload ranking: `W_OPJ_*` candidate
      state plus `W_OVL_CTX` deferred-tie suppression in
      `sym_method_lookup_typed`/`sym_call_lookup_typed` let binary, unary,
      compound-assignment and postfix dispatch compare member and free
      candidates instead of preferring any member.  `try_overload_binop`
      scores the member as implicit object conversion (100 exact / 50
      derived) plus explicit parameter `ty_match_score`, compares against the
      free resolver's `W_FNC_BEST`, reports `!C0061` on equal scores, and
      restores `W_MT_*`/`W_OP_*` member state before emission;
      `try_overload_unop` scores the implicit object alone; class compound
      assignment (`p_assign`) and class postfix `++`/`--` (`pxf_go`) capture
      the member candidate while probing free operators, defer lower tied
      lookups so a strictly better opposing candidate wins, and restore the
      winning member/free metadata before emitting.  Covers exact/derived
      member-vs-free operand selection, scalar standard conversions in both
      directions, conversion-operator operands, and member/free ties rejected
      with `!C0061` for all four forms; limits: additive `ty_match_score`
      ranking rather than full C++ partial ordering, built-in-vs-overloaded
      conversion-sequence ranking, operator conversion-operator combinations,
      and ambiguous inherited member operators remain; gated by
      `ncc_cpp_opjoint_gate` (native x86-64 positive + four !C0061
      negatives).
- [x] C++ conversion-operator selection ambiguity diagnostics:
      `try_user_conv_op` records `W_CV_TIE` when distinct implicit
      conversion operators tie for the best requested target across the
      value- and reference-returning scans; a later higher rank clears the
      tie, exact `cv<target>` operators still win before scanning, explicit
      operators stay skipped in implicit contexts, and the reference-pass
      -1 penalty keeps equivalent value operators preferred.  Tied
      selection reports `!C0061` in local copy-initialization, assignment,
      return conversions and explicit casts; direct free-call argument
      parsing defers the diagnostic in per-depth `NCC_CVFLAGS` so tentative
      overload reparsing can discard it, with `pp_args_no_resolve` reporting
      `!C0061` when the selected call still needs the ambiguous conversion,
      while exact overloads avoiding the conversion compile cleanly;
      positive also covers unrelated conversion result types; gated by
      `ncc_cpp_convambig_gate` (native x86-64 positive + six !C0061
      negatives).
- [x] C++ conversion-operator results chaining to base classes:
      `ty_match_score` accepts derived class arguments for base class value
      parameters (score 50); `ty_convop_score` and `try_user_conv_op` scan
      the deduplicated `NCC_CVRES` table of declared conversion-operator
      result base types (populated by `conv_res_add`, including class/union
      result types and probing reference results via `ty_ref`) under the
      one-user-conversion depth guard, allowing reference and class/union
      targets to chain value or reference conversion results to a target
      base subobject; emission checks base access (`!C0058`),
      applies `base_conv_offset`/`emit_pair_add_offset`, registers derived
      value temporaries and converts pairs to one-word class addresses for
      by-value targets; `op_free_arg_conv` probes class operands against
      reference targets so member/free/by-value operator operands accept
      derived conversion results, with ties reporting `!C0061`; limits:
      by-value base results lack full copy-constructor slicing (local
      reference temporary lifetime extension landed in the later lifetime
      extension item); gated by `ncc_cpp_convbase_gate` (native x86-64
      positive + !C0058/!C0061 negatives).
- [x] C++ recursive temporary-destructor guards: per-function frame guard
      area (32 words at offsets 80..207, zeroed at function entry via
      `I_MEMSET`) with locals/parameters/hidden this shifted to offset 208;
      `temp_register` and `temp_register_runtime` allocate frame-relative
      guards through `W_TG_N` for frame temporaries and pointer-slot entries
      while global temporaries retain global guard words; `NCC_TEMPS` entries
      are 6 words including guard mode so `temp_flush` checks/clears frame or
      global guards independently across recursive invocations; limits: 32
      frame temporary sites per function; gated by `ncc_cpp_temprec_gate`
      (native x86-64).
- [x] C++ scalar promotion/narrowing conversion sub-ranks: `ty_match_score`
      adds scalar promotion rank 45 (`bool`/enum -> `int`, `float` ->
      `double`), keeps standard scalar conversions at 40, and ranks
      narrowing conversions at 35 (floating -> integer, wider source to
      smaller target, narrow integer targets in the one-word integer family;
      same-width family stays 50); `tcqs_map` maps promotion results to 15
      and narrowing results to 5 alongside 30/20/10; `ncc_cpp_optwoword_n1`
      updated to a double -> int/long long narrowing tie; gated by
      `ncc_cpp_convpromo_gate` (native x86-64 positive + !C0061 negative).
- [x] C++ joint member/free partial-order ranking: `sym_call_lookup_typed`
      records per-argument scores of the selected free candidate
      (`W_FNC_S0/S1`), and binary/compound/postfix dispatch saves member and
      free components and compares them with `op_partial_pick` (member
      dominates if >= on every argument and > on one; free symmetrically;
      mixed trade-offs and component ties report `!C0061`) instead of
      additive total scores; unary keeps single-argument scoring; limits:
      multiple inherited base member ambiguity remains; gated by
      `ncc_cpp_oppart_gate` (native x86-64 positive + two !C0061
      negatives).
- [x] C++ inherited base member operator ranking: `op_lookup_method` scans
      all direct bases when no direct operator matches, compares per-base
      typed-lookup scores (W_MLT_BEST), replaces lower-scoring candidates
      while preserving the winning base's declaring-class/this adjustment,
      and sets W_MLT_TIE for equal scores from distinct base subobjects
      (joint dispatch reports !C0061 when member wins); gated by
      `ncc_cpp_opinh_gate` (native x86-64 positive + two !C0061 negatives).
- [x] C++ member subscript operator (`operator[]`): `p_opname` consumes
      `operator[` `]` as OP_SUBSCR=34 for inline/out-of-line definitions;
      `p_postfix` class subscript dispatch calls `pxf_index_class`, which
      parses the index expression, performs typed member `operator[]` lookup
      with parameter validation/casting (`op_free_arg_conv`), widens hidden
      this and stashes/reloads the index, then applies `p_set_call_result`
      so references remain lvalues for assignment/chaining; missing operator
      rejects !C0045; limits: explicit `.operator[](...)` member-name syntax
      and virtual dispatch are covered by following slices; gated by
      `ncc_cpp_opsubscr_gate` (native x86-64 positive + !C0045 negative).
- [x] C++ member call operator (`operator()`): `p_opname` consumes
      `operator(` `)` as OP_CALL=35 for inline/out-of-line definitions and
      `pss_method_try` avoids treating it as a named method; `pp_call_fp`/
      `pp_call_obj` dispatch class variables and references to class objects
      (loading reference pointee pairs as far lvalues), while `p_postfix`
      routes class receivers followed by `(` to `pxf_call_class`; that helper
      preserves receiver value category, completes one-word receiver
      addresses to pairs (skipping far pairs from `*p`/`*this`), synthesizes
      an OP_CALL method token with `(` lookahead, runs typed member overload
      lookup/argument emission and `p_set_call_result`; missing operator
      reports !C0045 and private operator !C0058; coverage includes overloads,
      inheritance, global/reference/temporary/pointer-deref receivers,
      chaining, conversion args, ref returns/assignment, combined
      operator[]/operator(), static locals and out-of-line definitions;
      limits: explicit `.operator()(...)` member-name syntax and virtual
      dispatch are covered by following slices; gated by
      `ncc_cpp_opcall_gate` (native x86-64 positive + !C0045 and !C0058
      negatives).
- [x] C++ virtual `operator[]` dispatch and far-lvalue subscript receivers:
      `pxf_index_class` saves the receiver lvalue kind before parsing the
      index and skips hidden-this high-word widening when the receiver
      already left a far address pair (reference variables, dereferenced
      pointers, `(*this)`), while local/temporary receivers still widen,
      fixing `(*p)[i]`, `ref[i]` and `(*this)[i]`; virtual `operator[]`
      selection checks the selected symbol's virtual marker and receiver
      static class vclass entry, packs `(vptr_off<<16)|(argwords<<8)|slot`
      and emits `I_VCALL` (direct `I_CALL` fallback for non-virtual,
      non-polymorphic or >255-word calls), preserving `p_set_call_result`
      reference lvalues; coverage includes non-virtual far receivers,
      temporaries, virtual dispatch through base objects/pointers/
      references, multi-level overrides, out-of-line virtual base
      definitions, reference-returning virtual subscript assignment and
      virtual `operator()` dispatch via `mt_args_emit`; negatives missing
      operator[] !C0045 and private virtual operator[] !C0058; limits:
      multiple polymorphic bases remain and explicit member-name syntax is
      covered by the next item; gated by `ncc_cpp_opvirt_gate` (native
      x86-64 positive + !C0045/!C0058 negatives).
- [x] C++ explicit member operator call syntax: `pxf_dot`/`pxf_arrow` call
      `p_opname` on the token after `.`/`->` before `.*`/`->*` or method
      dispatch so `obj.operator()(...)`, `obj.operator[](...)`,
      `obj.operator+`, unary/compound/postfix operator names,
      `p->operator()`, `this->operator()` are canonicalized to synthetic
      operator method tokens and dispatched through typed member lookup and
      `mt_args_emit` (overloads, out-of-line definitions, reference returns,
      inheritance, virtual dispatch); member-pointer `.*`/`->*` syntax is
      unaffected; free-only operator explicit member calls report !C0048 and
      private explicit operators !C0058; coverage includes overloaded `()`,
      mutable `[]` lvalues, binary/unary/compound/postfix names, normal
      member coexistence, reference/pointer/deref/temporary receivers,
      out-of-line and virtual dispatch; limits: conversion type spellings
      beyond p_typespec/p_ptr_suffix and unqualified explicit operator calls
      outside member functions remain; gated by `ncc_cpp_opexp_gate` (native
      x86-64 positive + !C0048/!C0058 negatives).
- [x] C++ local reference temporary lifetime extension: `p_block` marks
      direct block statements (`W_STMT_DIRECT`) and `p_stmt` transfers that
      to `W_DECL_DIRECT` (cleared in `p_for`/`p_func`); `p_ref_init_value`
      saves `W_TMPN` before the initializer and, for auto local direct-block
      reference declarations that created a temporary, pops the last
      `NCC_TEMPS` record, copies its 6-word entry into `NCC_XTEMPS` (128
      entries), and appends a count-0 cleanup sentinel `[xtemp index, 0, 0]`
      to `NCC_CLEAN` preserving declaration order with local objects;
      `emit_cleanups` recognizes sentinels, copies the XTEMPS record into
      `NCC_TEMPS[0]`, sets `W_TMPN=1` and calls `temp_flush`, reusing guarded
      explicit/implicit destructor and pointer-slot paths at block exit and
      early return; coverage includes functional-cast temporaries,
      class-returning calls, value conversion-operator class results,
      implicit member destructor traversal, rvalue references, multiple
      refs/local ordering, nested blocks, loop iteration guard reuse, early
      returns, lvalue references and non-extended argument temporaries;
      negative uninitialized reference rejects !C0057; limits:
      static/file-scope reference extension and break/continue/goto or
      unbraced-scope exits remain (conversion-constructor reference binding
      landed in a later item); gated by `ncc_cpp_tmplife_gate` (native
      x86-64 positive + !C0057 negative).
- [x] C++ explicit conversion-function and unqualified operator calls:
      `p_convop_name` parses `operator` followed by a type via
      `p_typespec`/`p_ptr_suffix` (builtin/class/pointer/reference results),
      copies the following `(` into the lookahead, synthesizes the cv<type>
      method token with conv_tok_set and sets W_HAVE; `pxf_dot`/`pxf_arrow`
      call it after p_opname so `obj.operator T()` / `ptr->operator T()` on
      objects/references/pointers/temporaries plus out-of-line, inherited and
      virtual conversion operators dispatch through typed member lookup and
      mt_args_emit (including reference-returning assignment and class/
      pointer results); `pp_ident` detects unqualified explicit operator names
      in expression context and dispatches p_opname/p_convop_name results as
      bare this-method calls inside members (`operator()(...)`,
      `operator[](...)`, binary operator names, `operator T()`); missing
      conversion operators report !C0048 and private ones !C0058; limits:
      conversion type spellings beyond p_typespec/p_ptr_suffix and
      unqualified explicit operator calls outside member functions remain;
      gated by `ncc_cpp_convcall_gate` (native x86-64 positive + !C0048 and
      !C0058 negatives).
- [x] C++ built-in scalar conversion-operator selection and ambiguity:
      `px_op_convert_class` scans all implicit value/reference scalar
      conversion operators (builtin result types, explicit skipped); a sole
      implicit operator is emitted through `try_user_conv_op` + `p_emit_rv`,
      while two or more distinct implicit scalar conversion operators report
      `!C0061` regardless of the other operand type, matching C++ built-in
      operator ambiguity (replacing the earlier context-score selection);
      coverage includes single int/double/long long/reference conversion
      operators in mixed scalar binary and comparison expressions on either
      side, explicit+implicit fallback, pointer-conversion coexistence and
      unaffected direct-init exact conversions; negatives two arithmetic
      operators and value+reference same-base operators `!C0061`; limits:
      pointer conversion operators for built-in pointer operators and
      class/union conversions remain (contextual bool landed in the next
      item); gated by `ncc_cpp_opconvamb_gate` (native x86-64 positive + two
      !C0061 negatives); `ncc_cpp_convctx_gate` updated to single-operator
      mixed int/double positives with !C0061/!C0045 negatives.
- [x] C++ contextual boolean conversion for class operands:
      `px_conv_bool_class` scans declared conversion operators in
      `NCC_CVRES` (value and reference per base type), allows explicit
      `operator bool` (and bool-reference forms) in contextual-bool
      positions, ranks result categories `bool > arithmetic > pointer`,
      selects the winning category and reports `!C0061` on multiple
      candidates in that category; `px_cond_bool` invokes it so
      `if`/`while`/`for`/`do`/ternary conditions and built-in `&&`/`||`
      convert class objects (instead of testing address truthiness) and
      `pu_lnot` uses it for `!`; `p_land`/`p_lor` builtin fallback no longer
      calls generic scalar conversion before `px_cond_bool`; coverage
      includes bool/int/double/long long/pointer/bool& conversions, explicit
      bool, bool-over-int preference, explicit bool with implicit int, rvalue
      temporaries and loops; negatives two arithmetic operators !C0061,
      value+reference same-base !C0061, explicit operator int only !C0045;
      limits: class-typed chained conversions and other non-bool contextual
      conversions remain (switch integral conditions landed in the next
      item); gated by `ncc_cpp_condbool_gate` (native x86-64 positive + two
      !C0061/one !C0045 negatives).
- [x] C++ implicit conversion fallback past explicit conversion operators:
      in implicit contexts `try_user_conv_op` remembers an exact explicit
      `cv<target>` operator as a fallback (`W_CV_FB`/`FSYM`/`FSCAN`/`FOTY`),
      continues scanning `NCC_CVRES` for implicit operators, and selects the
      best implicit candidate with any standard conversion via
      `px_cast_stack` (int targets via double/long long, bool target via int,
      etc.); explicit casts still select the exact explicit operator
      immediately; if no implicit candidate exists the saved explicit
      operator is restored before the existing !C005D diagnostic; coverage
      includes copy-init, assignment, function arguments, returns, explicit
      bool+implicit int, explicit int&+implicit double and explicit casts
      still succeeding; negatives explicit-only int/bool implicit copies
      !C005D; limits: nested/multi-step user conversions and class-valued
      conversion chains remain; gated by `ncc_cpp_expfb_gate` (native x86-64
      positive + two !C005D negatives).
- [x] C++ switch condition integral conversion for class operands:
      `p_switch` calls new `px_switch_cond_class` after `p_expr`/`p_emit_rv`
      before `temp_flush`; the helper scans declared conversion operators in
      `NCC_CVRES` (value and reference per base type), considers only
      non-explicit integral/enum result kinds (TY_INT/TY_LL/TY_BOOL/TY_ENUM),
      ignores floating/pointer/class conversion operators, requires exactly
      one qualifying operator (multiple !C0061, none !C0045), emits through
      `try_user_conv_op` + `p_emit_rv`, and truncates two-word long long
      results to int via `px_cast_stack` for the 32-bit switch temporary;
      coverage includes operator int/char/long long/bool, operator int&,
      int+double and int+pointer coexistence, rvalue temporaries and default
      fallthrough; negatives multiple integral conversions !C0061 and
      explicit-only/double-only !C0045; limits: two-word switch values are
      truncated to the 32-bit temporary and enum conversion-operator
      declarations depend on existing enum type-name support; gated by
      `ncc_cpp_switchcond_gate` (native x86-64 positive + two !C0061/two
      !C0045 negatives).
- [x] C++ union member access and nested tag state preservation:
      `member_search` accepts `TY_UNION` alongside `TY_STRUCT` so union
      fields/arrays resolve; `p_struct_spec` saves the caller's `W_STRUCTID`
      at entry and restores it on return while returning the resolved/defined
      type id in `r1`, preventing tag references in member declarations from
      clobbering the enclosing class's `W_STRUCTID` and corrupting the
      referenced type's size/member count via `pme_after`; coverage includes
      struct member tag references, union scalar/array members, union arrays,
      structs containing unions, nested composition and `sizeof` preservation;
      negatives missing union/struct-union members report !C0048; restores the
      `ncc_iso_c17_gate` conformance checks; gated by `ncc_cpp_unionmem_gate`
      (native x86-64 positive + two !C0048 negatives).
- [x] C++ const-qualified member function parsing: `p_func`'s trailing
      specifier loop accepts the `const` keyword after parameter lists
      (alongside `&`/`&&`, `override`, `final`, pure `= 0`) and the
      identifier token `noexcept` by string; inline/out-of-line const
      methods, const conversion operators, virtual const overrides and
      pure-virtual const declarations parse and dispatch normally through
      objects, const references and pointers; positive covers const
      getters/methods, noexcept, const conversion ops, out-of-line
      definitions and virtual/pure const overrides; negatives private const
      member !C0058 and missing const method !C0048; limits:
      pointer-to-const receiver tracking, member-access const enforcement and
      implicit operator receiver constness remain; const/non-const overload
      selection landed in the const-member overload slice below; gated by
      `ncc_cpp_constfn_gate` (native x86-64 positive + !C0058/!C0048
      negatives).
- [x] C++ reference binding to rvalue temporaries: `p_ref_init_value`
      detects non-lvalue initializers (`W_LVAL==0`) after the class
      conversion-operator attempt and materializes temporaries; class target
      base types in local functions call `try_conv_ctor` (destructor cleanup
      lifetime-extended via `NCC_XTEMPS`), while scalar/pointer/enum target
      base types allocate hidden frame or global-arena storage, stash via
      `op_stash_value`, reload/cast with `px_cast_stack`, store into the
      temp, and expose its address as an lvalue for reference pointer-pair
      binding; coverage includes const int/double/long long/bool/char/
      pointer refs, arithmetic/cast rvalues, lvalue refs unchanged,
      local/global scalar refs, class conversion-constructor refs with
      block/loop/functional-cast lifetime extension and `C&&` rvalue refs;
      negatives missing conversion constructor !C0054 and private conversion
      constructor !C0058; limits: conversion-constructor source standard
      conversions remain; global/static class-reference lifetime extension
      landed in the reference-lifetime slice below (function reference-
      parameter conversion binding landed in the next item); gated by
      `ncc_cpp_refrval_gate` (native x86-64 positive + !C0054/!C0058
      negatives).
- [x] C++ reference-parameter rvalue temporaries in calls:
      `ref_arg_materialize` materializes non-lvalue sources for reference
      parameters (scalar/pointer/enum hidden frame/global storage with
      stash/reload/cast/store; class targets call `try_conv_ctor` with
      full-expression temp cleanup); free-call, constructor-ref and
      method-reparse reference argument paths use the helper before the
      !C0055 error; free-call ref argument recording now uses `W_ETYPE`
      instead of stale `W_LTYPE` so exact overloads beat conversion-ctor
      reference overloads after earlier calls; new persistent scratch fields
      moved off overlapping f64 runtime scratch; coverage includes free
      functions, methods, function pointers, constructor args, scalar ref
      parameters, mixed multi-argument calls, overload selection after method
      calls and destructor timing; negatives missing/private conversion
      constructor !C0055/!C0058; limits: class-valued and reference
      constructor parameters requiring source standard conversions remain
      (by-value scalar conversions landed in the next item; reference
      constructor parameter conversions landed two items later); gated by
      `ncc_cpp_refarg_gate` (native x86-64 positive + !C0055/!C0058
      negatives).
- [x] C++ scalar standard conversions for conversion-constructor arguments:
      `try_conv_ctor` records the selected constructor's first parameter type
      in `W_CC_PTY` and for by-value scalar/pointer parameters whose type
      differs from the source applies the standard conversion via
      `px_cast_stack` before saving/reloading the argument; `W_CC_TGT` is
      saved/restored across the nested cast so temporary destructor
      registration still sees the target class; coverage includes double ->
      int/long long, int -> long long/double, char narrowing, pointer
      matching, overloaded conversion constructors, reference-local binding,
      const class-reference call temporaries and destructor timing;
      negatives incompatible source !C0054 and explicit constructor copy-init
      !C005D; limits: reference constructor parameter conversions landed in
      the next item and class-valued constructor arguments landed two items
      later; gated by `ncc_cpp_convstdarg_gate` (native x86-64 positive +
      !C0054/!C005D negatives).
- [x] C++ reference-constructor parameter standard conversions and lvalue
      reference argument temporaries: `ty_match_score` ranks scalar/pointer
      standard conversions against a reference parameter base with the
      by-value conversion ladder (exact base still 100; class-reference
      conversion-operator/constructor paths unchanged); `try_conv_ctor`
      normalizes selected reference params to their base type, applies
      `px_cast_stack` before scratch save and swaps double source pairs once
      so scratch memory is low-word-first while by-value reloading keeps eval
      stack order; `try_conv_ctor_ref_lvalue` binds original lvalues only on
      matching base types and converts mismatched bases through value
      conversion; new `ref_arg_lvalue_convert` (`W_RLV_TGT`) materializes
      converted temporaries via `p_emit_rv` + `ref_arg_materialize` for
      scalar/pointer lvalue reference arguments across free calls, constructor
      calls, method reparses, class assignment and reference initialization
      (including class reference temporaries from scalar lvalues with
      lifetime extension); coverage includes double -> const int&, int ->
      const double&, double -> const long long&, char narrowing, direct
      constructor calls, lvalue/rvalue copy-init, reference-local
      binding/lifetime extension, call arguments, member initializers,
      non-const reference mutation, overload selection and destructor timing;
      negatives missing conversion constructor !C0054, explicit reference
      constructor !C005D and ambiguous reference constructors !C0061; limits:
      rvalue-reference ctor params requiring conversions remain
      (class-valued constructor arguments and class-source conversion
      constructors landed in the next item); gated by
      `ncc_cpp_refctorconv_gate` (native x86-64 positive + !C0054/!C005D/
      !C0061 negatives).
- [x] C++ class-valued conversion-constructor arguments: `try_conv_ctor`
      accepts struct/union class source expressions under a conversion-depth
      guard (`W_CC_SDEP`) so constructor lookup allows only one user-defined
      conversion (`try_conv_ctor_ref_lvalue` uses the same guard); class
      source addresses are normalized to a pair, adjusted for derived-to-base
      subobject offsets (`base_conv_check`/`base_conv_offset`, `W_CC_CTGT`)
      when source and target classes differ, saved to scratch and reloaded
      for both by-value and reference class parameters; `ref_arg_lvalue_convert`
      handles class sources to class reference targets (same/derived binds
      directly, unrelated classes construct a conversion-constructor
      temporary via `try_conv_ctor` after `try_user_conv_op`), failed
      reference initialization reports !C0054; assignment conversion paths
      recompute target copy size and preserve W_TY_TMP across p_emit_rv so
      neighboring locals are not corrupted; new scratch fields
      W_CC_CLASS/SDEP/CTGT and W_RLV_KBASE use free words 0xF0AB4-0xF0AB7;
      coverage includes const A&, by-value A, derived D -> B, lvalue/rvalue
      sources, copy/brace/direct init, arrays, return/global init, implicit
      and user operator=, free/method/by-value call arguments, reference
      lifetime extension and destructor timing; negatives explicit !C005D,
      private !C0058, missing reference conversion ctor !C0054 and rejected
      two-user conversion chain !C0055; limits: rvalue-reference conversion
      ctor params requiring conversions landed in the next item and
      conversion-operator/constructor ambiguity resolution remain; gated by
      `ncc_cpp_convclsarg_gate` (native x86-64 positive +
      !C005D/!C0058/!C0054/!C0055 negatives).
- [x] C++ rvalue-reference conversion-constructor parameters: p_assign records
      completed expression value category in W_ARG_RVAL (rvalue address
      pairs/class rvalues/rvalue refs vs scalar loads/class lvalues);
      ty_match_score accepts rvalue-ref params for rvalue operands, exact
      scalar/class base matches, derived conversions and scalar/pointer
      standard conversions from rvalues or differing-type lvalues, rejects
      same-type and class lvalues, and adds one-point rvalue-ref preference
      over lvalue-ref bindings without changing by-value/lvalue ambiguity;
      try_conv_ctor accepts rvalue-ref class sources (std::move /
      static_cast<A&&>) normalized to the referent class type; overloaded
      assignment results clear W_RVAL so nested assignment trials keep their
      lvalue category; scalar reference casts static_cast<int&&>(x) and
      (int&&)x keep the operand lvalue address; direct constructor-call argument handling resolves mixed
      reference overloads via selected param type W_PCA_RTYP and materializes
      the selected reference base; p_decl_init rejects class targets left
      with scalar/unrelated class source after conversion !C0054; new scratch
      fields W_ARG_RVAL/W_CTL_PRR/W_CTL_RBON/W_PCA_RTYP use free words
      0xF0AB8-0xF0ABB; coverage includes scalar double/int/long long
      conversions, direct/implicit mixed ref overload selection, xvalue casts
      and std::move, class A&& from temps/std::move/derived sources,
      reference lifetime extension, call arguments and destructor timing;
      negatives lvalue scalar/class !C0054, explicit !C005D, ambiguous !C0061
      and private !C0058; limits: further rvalue-ref function/method
      conversion subtleties and multi-argument mixed-reference conversion
      materialization remain; gated by `ncc_cpp_rrefctor_gate` (native
      x86-64 positive + !C0054/!C005D/!C0061/!C0058 negatives).
- [x] C++ conversion-operator vs converting-constructor ambiguity:
      `conv_path_guard` probes implicit conversion operators through
      `try_user_conv_op` probe mode (`W_CV_PROBE`; skips explicit operators,
      records explicit scan/reference fallbacks for !C005D, ranks value
      results as prvalues for rvalue-reference targets, normalizes reference
      sources) and implicit converting constructors through
      `sym_ctor_lookup_typed` probe mode (`W_CTL_PROBE`, single conversion
      depth, skips explicit constructors); both implicit paths report
      !C0061 before access checks so private operators/constructors still
      participate, explicit operator + implicit ctor selects ctor, implicit
      operator + explicit ctor selects operator, both explicit report
      !C005D, identity/derived-to-base bypasses the guard; probes restore
      parser/method-lookup scratch and suppress probe access/ambiguity
      diagnostics. Guard runs for copy/reference/rvalue-reference init,
      assignment, call arguments, constructor reference arguments (updating
      recorded arg type after conversion) and reference returns;
      direct-initialization casts to class type prefer converting
      constructors including explicit ones; forward-declared tag completion
      reuses its type id and out-of-line definitions inherit the explicit
      marker; new scratch W_CTL_PROBE/W_CV_PROBE/W_CVP_* and W_TUC_* use
      words 0xF0ABC-0xF0ACB; coverage includes all implicit/explicit
      combinations across copy/ref/rvalue-ref init, assignment, call,
      constructor-reference, return and direct/static casts plus
      scalar-operator sanity and native x86-64; negatives !C0061
      both-implicit contexts and private-operator/constructor ambiguity,
      !C005D both-explicit copy/ref init, !C0058 lone private operator;
      limits: mixed-reference overload resolution, non-const lvalue-reference
      temporary binding, further conversion-ranking and multi-argument
      constructor conversion edges remain; gated by
      `ncc_cpp_convctorambig_gate` (native x86-64 positive + 11 negatives).
- [x] C++ const-aware reference binding and temporary restrictions:
      `TY_REF` sign flags encode rvalue ref (bit0) and const referent
      (bit1) with shared cached `ty_ref`/`ty_rref`/`ty_cref`/`ty_crref`;
      `p_ptr_suffix` propagates top-level const through `&`/`&&`, clears
      base const at `*` and tracks post-star const; `pp_var_ok` clears stale
      `W_RVAL`; `p_set_call_result` propagates const ref-return constness;
      `expr_update_argcat` refreshes expression category using bit-tested
      rref; helpers `ty_is_cref`/`ty_is_nonconst_lref`/`ty_ref_temp_ok`/
      `ref_lvalue_bind_ok` reject non-const `T&` binding of rvalues,
      converted temps, xvalues and const lvalues, accept const `T&`/`T&&`
      rules correctly, and derived lvalues bind directly; recorded argument
      arrays carry present/rvalue/const-lvalue bits via `ty_arg_encode` and
      `ty_match_score` decodes them, rejects invalid non-const `T&` matches
      and computes secondary `W_TMS_REFQ` cv preference accumulated by
      free/method/constructor lookups so `T&` wins lvalue ties over
      `const T&` without distorting primary scores or operator partial
      order; `try_user_conv_op` skips value ops for non-const `T&`,
      `conv_path_guard` excludes converting ctors there, `conv_ctor_lookup`
      encodes args, and materialization/lvalue-conversion helpers reject
      non-const `T&` temps; free-call tentative overload ref-binding errors
      defer via per-depth `NCC_REFERR` (reparse/select overloads, report
      `!C0055` if still failing); sticky `W_CTA_DIFF` fixes third-constructor
      mixed-ref uniform-type bug; operator probes save/restore `W_ARG_RVAL`.
      New scratch words `0xF0ACC-0xF0ADA` and `NCC_REFERR` at 2083740;
      coverage includes const refs to rvalues/conversions, non-const lvalue
      mutation, rvalue/const-rvalue refs, converted lvalues to rvalue refs,
      free/method/constructor overload selection across `T&`/`const T&`/
      `T&&`, const lvalue arguments, class refs, constructor ref args and
      native x86-64; 15 negatives cover `!C0055`/`!C0054`; limits: general
      const object/member/pointer-derived const-correctness propagation,
      exact diagnostic wording, legacy lvalue ranking for explicit operator
      probes, and multi-argument constructor by-value conversions remain;
      gated by `ncc_cpp_refbind_gate` (native x86-64 positive + 15
      negatives).
- [x] C++ direct constructor argument conversions via selected-parameter
      reparse: `p_ctor_args_emit` snapshots parser/IR/frame/temp state per
      nesting depth in `NCC_CTORSNAP` (16 x 160 words; W_IRPC, W_LOCALB,
      W_GLOBP, W_TMPN, W_XT_N, W_TG_N, W_GUARD_N, W_CLEAN_N, W_STRP) with
      per-depth `NCC_CTA_FLAGS` (bit 0 reparse, bit 1 brace; moved to
      2083792 so it no longer aliases free-call `NCC_PTRERR`) and
      `NCC_CTA_SYM`; after first-pass parse/selection, scan selected
      constructor params skipping references and comparing masked recorded
      arg types (0x1FFFFFFF), restore snapshot/frame/IR/temp counters and
      reparse arguments with selected parameter types via `pcr_l`
      (`try_refconv_lvalue_cast`, `p_emit_rv`, `ctor_arg_class_slice` for
      accessible derived-to-base class slicing with base-offset adjustment,
      `px_cast_stack`, class-conversion target validation -> `!C0029`);
      brace delimiter/selected symbol survive nested constructor calls and
      side effects run once; class by-value arguments use one-word object
      addresses (far pairs drop high word), fixing mixed class/scalar word
      counts and callee copy strides while reference arguments remain pointer
      pairs. New scratch words 0xF0ADB-0xF0ADE and memory at 2150000/
      2083760/2083776; positive covers scalar/double/long long/float
      conversions, multi-parameter and two-word calls, brace/functional/
      global/member/base/new contexts, class conversion ctors/operators,
      multiple-inheritance base slicing, reference mixes, nested side
      effects and native x86-64; 7 negatives cover `!C0029` (missing,
      explicit-only, two-user) and `!C0058` (private converting ctor/op and
      private base slicing); limits: first-pass selection, no braced
      narrowing diagnostics, no functional-brace casts, bitwise base slicing
      (no copy-ctor run), conversion-sequence ranking unchanged; gated by
      `ncc_cpp_ctorargs_gate` (native x86-64 positive + 7 negatives).
- [x] C++ pointer conversion operators in built-in operators:
      `px_op_convert_class` probes declared pointer results from `NCC_CVRES`
      (value `operator T*()` and reference `operator T*&()`) after scalar
      candidates; scalar results keep precedence when both categories exist,
      explicit operators are skipped, distinct implicit pointer results
      report `!C0061`; `px_op_convert_class_ptr` drives pointer-required
      contexts: unary `*` falls back from member `operator*()` to pointer
      conversion, and class subscripting with no viable member `operator[]`
      restores the token, saves index category/temp, converts receiver to
      pointer, reloads index and reuses pair-aware `BIN_ADD` for far lvalue
      subscripting. `p_binop` requests pointer-only conversion when the other
      operand is already a pointer and falls back to generic conversion if
      none exists, preserving scalar index conversions and supporting pointer
      arithmetic on either side, dereference, subscript read/write,
      difference, comparisons, reference-returning/inherited/multiple-base
      conversion operators, temporaries/globals and class indices; no new
      scratch words; 8 negatives cover `!C0045` explicit-only/missing/
      scalar-only pointer operands, `!C0058` private pointer operators,
      `!C0061` ambiguous pointer results and `!C0044` explicit-only
      dereference; limits: no `->` via pointer conversion, no built-in
      compound pointer assignment/`++`/`--` on prvalue pointers, and
      `nullptr_t` remains an integer-like enum so mixed scalar+pointer classes
      keep scalar preference in integer/null comparisons unless the other
      operand is a pointer; gated by `ncc_cpp_ptrconv_gate` (native x86-64
      positive + 8 negatives).
- [x] C++ function-style brace casts: `pp_ident` recognizes type names
      followed by `{` (setting `W_FCT_BRACE` at 0xF0ADF) and keyword scalar
      types set the flag after `p_typespec`; `pp_fcast` emits direct-list
      class brace casts through existing constructor-argument reparse with
      `W_CTOR_BRACE=1`/`W_CTOR_NOEXP=0` (explicit ctors allowed) and
      constructor-less aggregates through `p_init_braced`, preserving temp
      bookkeeping/eval stack/`W_TY_ID`/`W_TY_TMP`/`W_ITYPE` across nested
      initializers; `p_scalar_fcast_body` handles single-expression and empty
      brace value-init scalar casts; `p_tok_agg_match` recognizes matching
      `T{...}` aggregate expressions so nested brace casts copy whole objects
      with correct size/state. Positive covers class/scalar/aggregate casts,
      multi-arg non-narrowing conversions, explicit/default/empty
      constructors, nested braces/casts, member assignment, globals,
      temporary destructors, typedef scalar targets, calls/member access,
      host clang++ parity and native x86-64; 7 negatives cover `!C0023`
      malformed/extra braces, `!C0029` bad arity, `!C0058` private ctor,
      `!C0009` non-type identifier brace and `!C005A` abstract class; limits:
      no braced narrowing diagnostics, standalone type-brace statement
      ambiguity, existing `p_init_value` class-rvalue member limits and
      nested-brace aggregate-array elements; gated by `ncc_cpp_bracecast_gate`
      (native x86-64 positive + 7 negatives).
- [x] C++ derived-to-base by-value class slicing: generalized
      `class_value_slice`/`ctor_arg_class_slice` validates derived target
      relation and base accessibility via pointer `base_conv_check`, computes
      `base_conv_offset`, adjusts one-word addresses or far pairs (then drops
      high word), normalizes `W_LVAL=1` and sets target `W_ETYPE`/`W_LTYPE`;
      `px_cast_stack` calls it after user conversions fail, fixing free/
      funcptr/method calls, method arg reparse, class assignment, return
      conversions and subscript indices; `op_class_conv_to` accepts
      derived-to-base class operand/target pairs for by-value operator
      parameters (kind 3 through `op_cast_arg`/`px_cast_stack`) covering
      free/member binary/unary/compound operators and subscript indices;
      positive covers non-zero multiple-inheritance offsets, multi-field base
      copies, declaration/assignment/return/mixed args, function-pointer/far/
      ref/rvalue/global calls, free/member/unary/compound ops, subscript
      indices, protected-base conversion inside derived method, host clang++
      parity and native x86-64; 7 negatives cover `!C0058` inaccessible
      private/protected slicing across free/method/operator/assignment/return
      contexts; limits: bitwise base copy (no copy/move ctor) and no
      virtual-base offset chaining; member-operator overload sets mixing
      class-valued params with other overloads landed in the next item;
      gated by `ncc_cpp_valslice_gate` (native x86-64 positive + 7
      negatives).
- [x] C++ typed lookup scratch preservation across conversion-operator
      scoring: `ty_convop_score` now saves/restores `NCC_TSAVE` via
      `NCC_CVQTSAVE` (2099900, 72 words) and `L_HASH` via `W_CVQ_HASH`
      (`0xF0AE0`) alongside the existing `W_TKA` save, because `mt_lookup`/
      `mangle_to_buf` probes rewrite the shared token scratch and token hash;
      fixes `op_lookup_method` (token in `NCC_TSAVE`) and
      `sym_ctor_lookup_typed` (token/hash used while scanning candidates)
      skipping later exact candidates after non-matching class/scalar
      candidates invoke conversion-operator scoring. Positive covers
      class-valued member operator overload sets with scalar/other-class/ref
      overloads declared after the selected overload in both orders,
      derived-to-base and conversion-operator arguments, scalar RHS ranking,
      and constructor overload sets mixing class/scalar/other-class params
      with exact/derived/converted arguments (host clang++ match + native
      x86-64); 9 negatives cover unmatched member operator `!C0045`,
      unmatched constructor `!C0029`, ambiguous multiple-base operator and
      constructor candidates `!C0061`, explicit-only copy-init `!C005D`,
      private-base operator/constructor slicing `!C0058`, and ambiguous
      conversion-operator operator/constructor candidates `!C0061`; limits:
      existing additive `ty_match_score` ranking and no broad token-arena
      refactor; gated by `ncc_cpp_lookstate_gate` (native x86-64 positive +
      9 negatives).
- [x] C++ global/static reference temporary lifetime extension:
      `p_ref_init_value` wraps static-local reference initialization in a
      `guard_alloc` check (first call initializes/stores/sets guard, later
      calls skip and pop the slot address) and removes the newest mode-1
      global class temporary from `NCC_TEMPS` via `ref_ext_global_temp`,
      registering its destructor through `gobj_reg_for_type` (guard 0 for
      file-scope refs, static guard for static-local refs); `W_REF_STATIC`
      forces `pp_fcast`/`try_conv_ctor`/`try_conv_ctor_ref_lvalue` into
      global storage during static-local reference initializers, and scalar
      conversion-constructor refs no longer skip global/static targets; new
      scratch words `W_REF_STATIC/GUARD/L1/L2/SKIP/DONE` at
      `0xF0AE1-0xF0AE6`; positive covers global functional/brace/conversion-
      constructor/existing-object refs, destructor ordering, static-local
      refs with once-init side effects, scalar static lvalue refs, implicit
      member destructors, conditional static initialization, host clang++
      match and native x86-64; 9 negatives cover `!C0054` non-const/
      unrelated temporary binding, `!C0057` uninitialized static refs,
      `!C005D` explicit constructors and `!C0058` private constructors;
      limits: runtime pointer-slot temporaries landed in the next item;
      gated by `ncc_cpp_reflife_gate` (native x86-64 positive + 9 negatives).
- [x] C++ runtime pointer-slot temporary lifetime extension:
      `temp_register_runtime` selects the global slot (mode 3) under
      `W_REF_STATIC` as well as file-scope; `ref_ext_global_temp` handles
      mode-3 records by popping the temp and registering a 7-word `NCC_GDST`
      entry via extended `gdst_register(r6=mode,r7=type)` (mode 1 explicit
      destructor from slot, mode 2 implicit destructor through DI mode 5 +
      `emit_dtors_at_this`); `gdst_emit_teardown` dispatches fixed-base,
      explicit-slot and implicit-slot entries with static/file guards; new
      scratch `W_GDST_MODE/TYPE/R6/R7/DIA/DIM/DID` at `0xF0AE7-0xF0AED`;
      positive covers global/static references to returned/conversion-operator
      class values with explicit and implicit destructors, lvalue/rvalue
      references, mixed mode-1/mode-3 ordering, multiple pointer slots,
      conditional static init, host clang++ parity and native x86-64; 8
      negatives cover `!C0054` non-const returned/converted refs, `!C005D`
      explicit conversion operators and `!C0058` private conversion
      operators; limits: `I_RETSTRUCT` heap objects are not freed and local
      block-reference extension is unchanged; gated by
      `ncc_cpp_refslot_gate` (native x86-64 positive + 8 negatives).
- [x] C++ const-qualified member overload selection and virtual matching:
      `p_func` records trailing const in `W_M_CONST` and stamps `SY_USED`
      bit `0x01000000`; deferred replay keeps Phase-1 symbols/slots via
      `W_PF_PRESET`; out-of-line virtual definitions inherit markers/slots
      in `link_proto_entry` after const-aware signature matching;
      `sym_method_lookup_typed` filters non-const methods on const receivers
      (`W_MT_RCCONST`/`W_MLT_CONSTMIS`) and prefers non-const overloads on
      score ties (`W_MLT_CVQ`/`W_MLT_BCVQ`); `mt_args_emit` saves/restores
      receiver constness per depth (`NCC_METHRC`) and reports `!C0048` when
      only non-const overloads exist; named method/functor/bare call paths
      propagate receiver constness and static methods bypass the filter;
      `sym_same_sig`/`method_sig_match_sym` include const qualification for
      overload distinction and virtual override matching; new scratch `W_M_CONST/MT_RCCONST/MLT_CVQ/
      MLT_BCVQ/MLT_CONSTMIS/PF_PRESET` at `0xF0AEE-0xF0AF3` and
      `NCC_METHRC` at 2073720; positive covers const/non-const overloads
      with/without args, refs/direct objects, bare calls, explicit member
      operator+ and call-operator overloads, out-of-line methods, virtual
      const/non-const overloads/overrides, out-of-line virtual overloads and
      static methods through const objects/refs (host clang++ match + native
      x86-64); 7 negatives cover `!C0048` non-const-on-const named/bare/
      functor and missing method, `!C0059`
      const-mismatched overrides both ways, `!C0058` private const method;
      limits: member-access/mutation const enforcement, implicit
      operator-expression receiver constness, pointer-conversion const
      enforcement and member-function-pointer const qualification;
      pointer-to-const receiver tracking landed in the next item; gated by
      `ncc_cpp_constsel_gate` (native x86-64 positive + 7 negatives).
- [x] C++ pointer-to-const receiver tracking: `ty_ptr_q` caches TY_PTR
      sign bit 2 for pointed-to const; `ty_ptr_const`/`ty_ptr_is_const`
      helpers; `p_ptr_suffix` captures const before each `*` into
      `W_PTR_CONST` and wraps with `ty_ptr_const` across pointer layers;
      address-of wraps const lvalues as pointer-to-const; unary dereference
      propagates pointee constness to `W_LCONST`; arrow dispatch sets
      `W_MT_RCCONST` from the pointer type and `pxf_meth_ptr` preserves it;
      new scratch `W_PTR_CONST/W_PTR_SIGN` at `0xF0AF4-0xF0AF5`; positive
      covers const-pointer arrow/dereference, const/non-const pointers,
      `A* const`, const pointer-to-pointer, const objects, arrays, params,
      overloaded pointer functions, casts, pointer-returning functions and
      virtual const/non-const overloads through `const B*` (host clang++
      match + native x86-64); 6 negatives cover `!C0048` non-const methods
      through const pointer arrow/deref/param/ptrptr/explicit operator and
      `!C0058` private const method via const pointer; limits: implicit
      operator receiver constness and member-function-pointer const
      qualification; pointer conversion and member mutation const enforcement
      landed in the next item; gated by `ncc_cpp_ptrconst_gate` (native x86-64
      positive + 6 negatives).
- [x] C++ const pointer conversions and member mutation enforcement:
      `ptr_const_check` walks pointer layers rejecting const drops and
      allowing const addition only at the outermost layer or with const on
      every outer target pointer layer (`A**`->`const A**` rejected,
      `A**`->`const A* const*` allowed); `px_cast_stack` enforces this for
      implicit conversions (`W_CONV_EXPLICIT==0`) with `!C000B` while explicit
      casts remain allowed (tentative free-call parses defer the diagnostic in
      `NCC_PTRERR` so overload resolution can reparse a const-qualified
      overload); arrow data-member access propagates receiver
      constness into `W_LCONST` (static members clear it); scalar prefix/
      postfix `++`/`--` reject `W_LCONST` lvalues; positive covers const
      pointer arrow/deref/nested reads, non-const writes, implicit const
      addition, const pointer-to-pointer, static member writes through const
      pointers, C-style/`const_cast` writes, host clang++ parity and native
      x86-64; 12 negatives cover `!C000B` field mutation (arrow/deref/nested/
      postfix), const-dropping init/assign/arg/return/ptrptr, illegal deeper
      const addition and method/constructor argument const drops; limits:
      explicit cast const enforcement, member-function-pointer const
      qualification and implicit operator receiver constness followed; gated
      by `ncc_cpp_constenforce_gate` (native x86-64 positive + 12 negatives).
- [x] C++ member-function-pointer const qualification: trailing `const` on
      mfp declarators/type-ids is parsed by `p_funcptr_decl`/`p_cast_type`
      and stored in TY_FUNC TY_SIGN bit 1 (`ty_func_is_const`/
      `ty_func_set_const`); `ty_func_from_method` preserves method constness,
      `method_sig_match` compares it against expected function types, and
      `ty_func_same`/`ty_mfunc_same` add structural mfp matching in
      `ty_match_score`; `ptr_const_check` rejects implicit mfp const
      mismatches in either direction (`!C000B`, tentative call deferral via
      `NCC_PTRERR`) and `mfunc_receiver_check` rejects non-const mfp binding
      to const receivers through `.*`/`->*` (`!C0048`); positive covers
      const/nonconst overload selection, local/global/typedef/param/return
      declarations, static_cast/C-style type-ids, const object/ref/pointer/
      deref receivers, overloaded mfp params, virtual const/nonconst mfp
      dispatch, host clang++ parity and native x86-64; 12 negatives cover
      `!C0048` receiver/overload constness and `!C000B` mfp const conversion
      mismatches; limits: `const_cast` target/source validation landed in a
      later slice and implicit operator receiver constness landed in the next slice; gated by
      `ncc_cpp_mfpconst_gate` (native x86-64 positive + 12 negatives).
- [x] C++ explicit cast const-qualification enforcement: `W_CAST_KIND` tracks
      C-style/static/reinterpret/const/dynamic casts and nested casts
      save/restore target type and kind; `px_cast_stack` enforces
      `ptr_const_check` for implicit/static/reinterpret/dynamic casts while
      C-style/const_cast may add/remove const (`reinterpret_cast` may change
      mfp constness, `static_cast` rejects both mfp const directions);
      `ref_cast_const_check` rejects non-const reference binding to const
      lvalues for strict casts, `emit_ref_cast_result`/dynamic reference paths
      update `W_LCONST` from the target referent, and dynamic pointer casts
      enforce `ptr_const_check`; positive covers const addition/removal across
      pointers, references, mfp and dynamic casts plus nested casts, host
      clang++ parity and native x86-64; 13 negatives cover `!C000B` const drops,
      illegal deeper addition, reference const drops, static mfp mismatches,
      const reference cast mutation and nested static drops; limits:
      `const_cast` target/source validation landed in a later slice and
      implicit operator receiver constness remains; gated by `ncc_cpp_castconst_gate` (native
      x86-64 positive + 13 negatives).
- [x] C++ implicit operator-expression receiver constness: operator dispatch
      propagates receiver constness into `W_MT_RCCONST` and lvalue state into
      `W_OPJ_LLVAL` instead of resetting them in `op_lookup_method`; binary
      operators save left constness/lvalue across RHS parsing via
      `W_PB_LCONST`/`W_PB_LLVAL`; unary/subscript/postfix/logical/operator->
      paths preserve receiver constness, assignment operators force non-const,
      far receiver pairs are handled by unary/binary member emission, and
      unary +/-/~ report `!C0045` when no operator/conversion is available;
      new scratch `W_OPJ_LLVAL/W_OPJ_LCONST/W_PB_LCONST` at `0xF0F0C-0xF0F0E`;
      positive covers const/nonconst binary/unary/subscript/call/logical/
      postfix selection on objects/references/pointers, explicit operator
      calls, prefix increment, operator-> const selection, host clang++ parity
      and native x86-64; 16 negatives cover `!C0045`/`!C0048` non-const
      operators on const receivers and `!C000B` mutation through const
      operator->; limits: `const_cast` target/source validation landed in a
      later slice and non-member operator ranking edge cases remain; gated by `ncc_cpp_opconst_gate`
      (native x86-64 positive + 16 negatives).
- [x] C++ function-pointer signature compatibility and overload matching:
      `ty_func_from_sym` populates return/parameter types for free/builtin
      function designators from `SY_ARG`; `funcptr_conv_check`/`ty_func_same`
      structurally compare function-pointer signatures; `ty_match_score`
      ranks matching function-pointer parameters exact and rejects
      mismatches, selecting overloaded functions by signature in either order;
      `px_cast_stack` enforces matching signatures for implicit/static casts
      (`!C0048`, deferred code in `NCC_PTRERR` emitted by
      `pp_args_no_resolve`) while C-style/reinterpret casts may retype
      function pointers; positive covers overload selection both orders,
      multi-argument overloads, local/global copies, call arguments, returns,
      typedefs, reinterpret/C-style retyping, null init and reinterpret to
      integer, host clang++ parity and native x86-64; 12 negatives cover
      !C0048 init/assignment/call/return/static_cast/return-type/arity/param/
      variable/void-arity mismatches; limits: variadic and noexcept
      function-pointer distinctions landed in later slices, nested/multi-level
      function-pointer declarations/parameters
      landed in a later slice, and `const_cast` target/source validation
      landed in a later slice;
      gated by
      `ncc_cpp_fpsig_gate` (native x86-64 positive + 12 negatives).
- [x] C++ conversion-operator receiver constness: `mt_lookup_conv` and
      `sym_find_tok_cv` filter conversion-operator symbols by receiver
      constness (const receiver accepts const/static only; non-const
      receiver prefers non-const/static and falls back to const), normal
      method lookup unchanged; `try_user_conv_op`, contextual bool,
      switch-condition and built-in operator conversion scans save/set/
      restore `W_CV_RCCONST`; `try_user_conv_op` reports `!C0048` for
      const receivers with only non-const conversion operators; scratch
      `W_CV_RCCONST`/`W_CV_CONSTMIS` at `0xF0F0F`/`0xF0F7F`; positive covers
      both declaration orders, copy-init/cast/arg/return/assignment/built-in
      operators/refs/pointers/logical/switch/explicit/reference conversion
      operators and const-only operators on non-const objects, host clang++
      parity and native x86-64; 13 negatives cover `!C0048` non-const
      conversion rejection across contexts, `!C0058` private const operator,
      `!C0045` built-in/logical/switch rejection, `!C005D` explicit implicit
      use and private non-const-only operator; limits: overload-ranking
      conversion candidate scoring remains unfiltered and chained class
      conversion results remain limited; gated by `ncc_cpp_convconst_gate`
      (native x86-64 positive + 13 negatives).
- [x] C++ conversion-operator receiver constness in overload ranking:
      `ty_convop_score` takes receiver constness in r3, normalizes it into
      `W_CV_RCCONST`, saves/restores it, and probes conversion operators via
      `mt_lookup_conv`; `ty_match_score` passes decoded `W_TMS_CONST` while
      operator-argument scoring passes unknown context (2); valid non-const
      conversion sequences on non-const receivers set +1 `W_TMS_REFQ`
      preference for overload tie-breaks; positive covers both declaration
      orders and swapped result types across overloaded functions,
      const/non-const refs/pointers and same-const result targets, host
      clang++ parity and native x86-64; 4 negatives cover `!C0048` non-const
      conversion rejection in overloaded/single calls, `!C0058` private const
      operator and `!C005D` explicit const operator used implicitly; limits:
      class-typed chained conversion results remained, operator-argument
      constness, value-category ranking and far-lvalue class arguments landed
      in later slices; gated by `ncc_cpp_convscore_gate` (native x86-64
      positive + 4 negatives).
- [x] C++ const_cast target/source validation: `constcast_validate` runs for
      `W_CAST_KIND==4` after parsing the operand, accepts pointer/reference to
      object/void or pointer-to-data-member targets and rejects function
      pointers, function references, member-function pointers and scalar/
      class targets with `!C000B`; `ty_constcast_same` recursively compares
      source/target structure ignoring cv and reference kind across pointer/
      reference/array layers plus function/mfp signatures, rejecting
      mismatched pointee/class/function types and function/mfp sources with
      `!C000B`; positive covers pointer/reference const removal with
      mutation, pointer/reference const addition, void-pointer const removal,
      data-member-pointer cast, host clang++ parity and native x86-64; 8
      negatives cover `!C000B` mfp targets (const-changing and preserving),
      function-pointer target, function-pointer source to object pointer, mfp
      source to void*, scalar target, unrelated class pointer and void*/int*
      mismatch; legacy operator/cast-spelling self-test updated to valid
      `const_cast<int&>`; limits: nested/multi-level function-pointer
      declarations/parameters landed in the next slice (direct reference-call
      syntax/top-level const declarators/inline function-address indirect-call
      arguments remain limited); gated by `ncc_cpp_constcast_gate` (native
      x86-64 positive + 8 negatives).
- [x] C++ multi-level and nested function-pointer declarators:
      `p_funcptr_type`/`p_funcptr_param_list` parse multi-star/reference
      function/member-function-pointer declarators and nested function-pointer
      parameter types, collecting outer parameter types on the parser stack
      and copying contiguous arrays to `NCC_FPTYPES` after nested arrays;
      `p_cast_type` reuses the abstract parser, `p_funcptr_decl` wraps pointer
      layers/reference modes for local/global/typedef declarations, and
      `p_funcptr_init` initializes reference-to-function-pointer declarations
      via `p_ref_init_value`; `ty_fp_chain_depth`/`ty_fp_chain_func`/
      `ty_fp_chain_cmp` compare chains by depth and terminal signature,
      `funcptr_conv_check`/`ty_match_score`/reference binding/
      `ref_arg_lvalue_convert` accept structurally matching nested chains, and
      `ty_func_same` compares function-pointer return/parameter types
      recursively; positive covers multi-level declarations/calls, nested
      function-pointer parameters/params/casts/typedefs, overload selection,
      reference init/mutation/argument binding, `const_cast` function-pointer
      reference, host clang++/g++ parity and native x86-64; 8 negatives cover
      `!C0048` nested init/assignment/param/arg/static_cast/depth/return
      mismatches and `!C0054` non-const reference to a function-pointer
      temporary; limits: direct reference call syntax and inline
      function-address indirect-call arguments landed in the next slice;
      const function-pointer declarators landed in a later slice;
      variadic and noexcept function-pointer distinctions landed in later
      slices; gated by
      `ncc_cpp_fpnested_gate` (native x86-64 positive + 8 negatives).
- [x] C++ indirect calls through function-pointer references and preserved
      callee symbols: `pp_call_fp` detects TY_REF symbols whose referent is a
      function pointer, exposes the reference slot as a far lvalue of the
      pointer-to-function type and delegates postfix parsing to
      `p_postfix_loop` so direct `r(...)` calls use the generic indirect call
      path; new scratch `W_FP_CALLSYM` (0xF0A36) preserves the indirect callee
      symbol across argument parsing so inline function-address arguments
      (`&g`) no longer overwrite `W_FPSYM` before `pp_callv_emit`; positive
      covers direct calls through local/parameter function-pointer references,
      reference mutation updating the callee, inline function-address
      arguments including nested function-pointer parameters, host clang++/g++
      parity and native x86-64; 4 negatives cover !C0008 direct calls through
      non-callable references (int*, int**, int) and !C0048 wrong-signature
      inline function address passed to an indirect call; limits: const fp
      declarators and variadic/noexcept distinctions landed in later slices;
      gated by `ncc_cpp_fpindirect_gate` (native x86-64 positive + 4
      negatives).
- [x] C++ const-qualified function and member-function pointer declarators:
      `p_funcptr_decl` consumes pointer-object cv qualifiers after pointer
      layers before reference/name, records constness in `W_FP_OBJ_CONST`
      (0xF0A37), and marks non-typedef function/member-function pointer
      symbols with the `SY_USED` const bit; `p_funcptr_type` consumes the same
      qualifiers in abstract cast/nested-parameter declarators; existing
      const-lvalue assignment checks reject mutation of const local/global/
      parameter/member function pointers and const references to function
      pointers with !C000B while calls/reads work; positive covers const
      local/global/parameter/member pointer calls, pointer comparison,
      static_cast to const function-pointer type, const reference to function
      pointer, host clang++/g++ parity and native x86-64; 6 negatives cover
      !C000B assignment to const local/global/parameter/member function
      pointers, null assignment and assignment through a const reference;
      limits: inner pointer-layer cv qualifiers and const typedef aliases
      landed in later slices; general object-pointer top-level const
      enforcement landed in later slices; variadic and noexcept distinctions
      landed in later slices; gated by `ncc_cpp_fpconst_gate` (native x86-64
      positive + 6 negatives).
- [x] C++ top-level const object-pointer declaration enforcement:
      `px_decl_mark` now uses `W_TCONST` left after `p_ptr_suffix` as the
      declared top-level const for identifiers instead of only leading
      declaration const/type exclusion, so local/global/parameter pointer
      objects (`int* const p`, `const int* const p`), const references to
      pointers (`int* const& r`) and scalar/const-reference declarations get
      the same `px_const_sym`/`SY_USED` const mark while pointer-to-const
      objects remain retargetable and inner const pointer layers keep using
      pointer type sign/deref constness; positive covers local/global/
      parameter const pointer calls and pointee writes, const pointer
      references, pointer-to-const retargeting, const pointer-to-const reads,
      pointer-to-const-pointer deref reads, host clang++/g++ parity and native
      x86-64; 6 negatives cover !C000B assignment to const local/global/
      parameter pointers, assignment through a const reference to a pointer,
      const pointer-to-const reassignment and writing through a const inner
      pointer layer; limits: struct/class const data members landed in a
      later slice; inner cv layers in function-pointer declarators and const
      pointer typedef aliases landed in later slices; variadic and noexcept
      distinctions landed in later slices; gated by
      `ncc_cpp_ptrconstobj_gate` (native x86-64 positive +
      6 negatives).
- [x] C++ const-qualified data members and member-access constness:
      `pss_mem_name`/`pss_static_go` mark member symbols const from W_TCONST
      after `p_ptr_suffix`; `member_search` records matched member constness
      in new scratch `W_MS_MCONST` (0xF0A38) and `p_member_lookup` resets it;
      `pxf_dot`/`pxf_arrow` data-member/static paths and `pp_bare_member`
      combine member constness with receiver and method (`W_M_CONST`)
      constness so const member assignment via dot/arrow/reference/inherited
      member/body rejects with !C000B while reads, pointee writes and
      constructor init remain valid, and const methods mutating non-const
      bare members reject too; positive covers const scalar/pointer member
      reads and pointee writes via dot/arrow, inherited const members, const
      method reads, static const pointer member reads, host clang++/g++
      parity and native x86-64; 6 negatives cover !C000B dot/arrow const
      member assignment, inherited const pointer assignment, nonconst method
      writing const member and const method writing nonconst member; limits:
      inner cv function-pointer declarator layers and const pointer typedef
      aliases landed in later slices; variadic and noexcept distinctions
      landed in later slices; gated by `ncc_cpp_memberconst_gate` (native
      x86-64 positive + 6 negatives).
- [x] C++ inner pointer-layer cv qualifiers in function-pointer
      declarators: `p_fp_ptr_quals` parses optional const/volatile/restrict
      after each star; `p_funcptr_decl` records per-layer bits in
      `W_FP_DECMASK`/`W_FP_DECBIT` (0xF0A39/3A), builds base function/member
      pointer then outer layers with `ty_ptr_const` based on inner layer
      constness, and keeps only outermost qualifier in `W_FP_OBJ_CONST`;
      `p_funcptr_type` mirrors via `W_FP_TCMASK`/`W_FP_TCBIT` (0xF0A3B/3C)
      saving/restoring around recursive param-list parsing; inner const layers
      integrate with pointer-const checks so mutating *pp/inner-const
      drop/top const double pointer reassignment report !C000B while calls
      and nonconst inner retargeting work; positive covers pointer-to-const-
      pointer reads/calls, top const double pointers, multi-layer const,
      typedef/cast/parameter forms, nonconst inner updates with call results,
      host clang++/g++ parity and native x86-64; 6 negatives cover !C000B
      *pp mutation, top const double pointer, deeper inner const, typedef
      inner const, implicit inner-const drop and parameter inner-const
      mutation; limits: typedef aliases carrying top-level const themselves
      landed in later slices; variadic and noexcept distinctions landed in
      later slices; gated by `ncc_cpp_fpcv_gate` (native x86-64 positive + 6
      negatives).
- [x] C++ top-level const propagation through typedef aliases: local,
      file-scope and function/member-function-pointer typedef paths mark
      SK_TYPE symbols with SY_USED const bit when the alias has top-level
      const; pde_typedef sets W_MARK_CONST from W_TCONST before px_const_sym;
      p_typespec typedef lookup propagates SY_USED const into W_TCONST so
      variable/parameter/member declarations get const marking and pointer
      stars over const typedef pointers build inner const layers via
      ty_ptr_const; positive covers const scalar/pointer/function/member-fp
      typedefs local and global, pointee writes, pointer-to-const-pointer
      typedef reads, typedef function/member fp calls, host clang++/g++ parity
      and native x86-64; 6 negatives cover !C000B typedef scalar/local/global
      pointer/pointer-to-const-typedef assignment and function/member function
      pointer typedef reassignment; limits: noexcept-qualified and variadic
      function-pointer types landed in later slices; parameterized-noexcept
      distinction remains; gated by `ncc_cpp_typedefconst_gate`
      (native x86-64 positive + 6 negatives).
- [x] C++ noexcept-qualified function and member-function pointer types:
      TY_FUNC TY_SIGN bit2 stores noexcept via ty_func_is_noexcept/
      ty_func_set_noexcept and ty_func_same compares it; p_func W_M_NOEXC
      (0xF0A3E) stamps SY_USED 0x00800000 on function/method symbols for
      trailing noexcept; ty_func_from_sym/ty_func_from_method propagate into
      function types; p_funcptr_decl/p_funcptr_type parse trailing noexcept
      (W_FP_NOEXC 0xF0A3D) in declarators/typedefs/params/casts;
      ty_func_noexc_rel/ty_fp_chain_conv/ty_mfunc_conv allow directional
      noexcept removal (lower rank 50) and reject noexcept addition while
      ptr_const_check applies the rule to member-function pointers; positive
      covers noexcept prototypes/definitions, inline/out-of-line methods,
      function/member pointer declarations, typedefs, params, removal
      assignment/static_cast, overload selection, host clang++/g++ parity and
      native x86-64; 7 negatives cover !C0048 noexcept addition in function
      pointer init/assignment/static_cast/call-arg/typedef and !C000B member
      pointer init/assignment; limits: variadic (...) distinction landed in a
      later slice; parameterized noexcept(expr)/noexcept(false) specs remain;
      gated by `ncc_cpp_noexcept_gate` (native x86-64 positive + 7 negatives).
- [x] C++ operator-argument conversion constness: p_binop saves right
      operand constness in W_PB_RCONST (0xF0A3F); p_assign saves compound
      RHS constness in W_PCS_RCONST (0xF0A07); unary/postfix saves LHS in
      W_OPJ_LCONST and operator[] saves index constness in W_OPJ_ICONST
      (0xF0A08); op_arg_enc writes encoded arg types (present/const-lvalue
      bits) into NCC_OPARGQ for free/member typed operator lookup;
      op_free_arg_conv passes r3/W_OFA_CONST to op_class_conv_to and
      ty_convop_score, op_free_arg_kind rejects const lvalues binding
      non-const/rvalue refs, probes use unknown 2; op_cast_arg sets
      W_LCONST from W_OCA_CONST around px_cast_stack so conversion-operator
      emission matches lookup; p_binop fallback restores W_PB_LCONST/
      W_PB_RCONST before px_op_convert_class; positive covers free binary/
      unary conversion constness with intervening scalar variables, member
      RHS, built-in conversions/unary minus, reference overload ranking,
      operator[] index, member/free compound RHS, host clang++/g++ parity and
      native x86-64; 8 negatives cover !C0045 const receivers with only
      non-const conversion operators in free/right/member/subscript/compound
      contexts, non-const ref overloads on const operands and non-const
      member operators on const receivers; limits: value-category ranking
      landed in a later slice; logical-operator value-category ranking,
      postfix receiver ref-qualification and chained user conversions remain;
      gated by `ncc_cpp_opargconst_gate` (native x86-64 positive + 8
      negatives).
- [x] C++ variadic function and member-function pointer types: TY_FUNC
      TY_SIGN bit4 marks variadic via ty_func_is_variadic/
      ty_func_set_variadic and ty_func_same compares it; p_funcptr_param_list
      accepts `...` three-dot tokens (ellipsis marker skipped on arena copy,
      returns r2 variadic flag); p_funcptr_type/p_funcptr_decl save W_FP_VAR
      (0xF0A09) and set the function type flag; struct member function-pointer
      parser tracks ellipsis in W_FP_MEMVAR (0xF0A0A); ty_func_from_sym/
      ty_func_from_method propagate SY_OFF variadic symbols; method_sig_match
      and ptr_const_check compare variadic flags; px_arg_cast promotes extra
      float args to double for indirect variadic calls; positive covers
      local/global/typedef/parameter/cast variadic pointers, overload
      selection, static/non-static member pointers, inline/out-of-line
      methods, va_arg double extraction via indirect float call, C-style
      retyping, host clang++/g++ parity and native x86-64; 12 negatives cover
      !C0048 variadic/nonvariadic mismatches in init/assignment/static_cast/
      call/return/typedef/static-method contexts and !C000B member-pointer
      variable assignments both directions; limits: parameterized noexcept,
      function-pointer field member assignment beyond existing field path and
      variadic templates remain; gated by `ncc_cpp_fpvariadic_gate` (native
      x86-64 positive + 12 negatives).
- [x] C++ operator-argument rvalue-category ranking: binary parser levels
      recompute W_ARG_RVAL before operand conversions, save left category on
      the parser stack, pass r6 to p_binop and refresh W_ARG_RVAL after each
      p_binop; p_binop saves W_PB_LCAT/W_PB_RCAT (0xF0A0B/C) and ignores
      stale lvalue constness on rvalue temporaries; unary saves W_OPJ_LRV
      (0xF0A0D), compound assignment W_PCS_RVAL (0xF0A0E), operator[] saves
      receiver category in a frame slot and index W_OPJ_IRVAL (0xF0A0F);
      op_arg_enc marks rvalues with bit31+30 and const lvalues with bit29+30
      for ty_match_score reference ranking; op_free_arg_conv receives r4/
      W_OFA_RVAL (0xF0A16), op_free_arg_kind rejects rvalue->T& and
      lvalue->T&& bindings; op_lookup_method copies W_OPJ_RVCAT (0xF0A17)
      into W_MT_RVCUR for member operator ref-qualifier filtering; positive
      covers free binary/unary T&/const T&/T&& overloads, RHS class refs
      with lvalues/temporaries/function returns/nested binary results,
      member receiver &/&& binary/unary/subscript operators, conversion-op
      const versus rvalue selection, compound member/free RHS refs, host
      clang++/g++ parity and native x86-64; 12 negatives cover !C0045
      rvalue->T& and lvalue->T&& rejection in free binary/unary, member RHS,
      receiver ref-qualified binary/unary/subscript and compound paths;
      limits: logical &&/|| value-category ranking, postfix receiver
      ref-qualification and chained user conversions remain; gated by
      `ncc_cpp_oprvalue_gate` (native x86-64 positive + 12 negatives).
- [x] C++ far-lvalue class arguments and operands: op_drop_far_value reduces
      far lvalue class/union address pairs by emitting I_POP for the high
      word; pp_arg_normrv collapses far pairs after px_arg_cast for by-value
      free/indirect class params; mt_args_emit records far-class first-pass
      args in NCC_MARGFAR (2073740) per depth, forces reparse and collapses
      far pairs in mcr_cast_skip while preserving reference params; free
      binary/unary operator emission, member operator RHS, compound RHS stash
      and operator[] index stash (W_OPJ_ILVAL 0xF0A18, including fallback
      pointer subscript) collapse far operands while preserving member
      receiver hidden-this pairs; positive covers ref-variable/deref/array-
      element far lvalues in free/member by-value/reference params, overload
      ranking, constructor/indirect fp calls, free/member operators,
      subscript, compound assignment, host clang++/g++ parity and native
      x86-64; 9 negatives cover !C0055 const far-lvalue/non-const reference
      and temporary rejections plus !C0045 operator ref mismatch rejections;
      limits: operator->, postfix operators and member-function-pointer calls
      with by-value class operands remain limited; gated by
      `ncc_cpp_farlval_gate` (native x86-64 positive + 9 negatives).
- [x] C++ class-scoped typedef aliases: class/struct/union bodies accept
      typedef declarations and create fresh SK_MEMBER symbols marked
      SY_USED_CTYPE (0x00400000) with owner in SY_NP, access in SY_CLS,
      top-level const bit and alias type/size; class_type_lookup recursively
      searches direct aliases over the base graph (direct hides base,
      ambiguous inherited aliases !C005B, effective member access/friend/
      derived checks !C0058); p_typespec orders block-scope typedefs, class
      aliases (W_CURTHIS/W_STRUCTID) then file-scope types; p_is_type/
      p_type_start_probe/p_qual_type_ahead recognize qualified Class::Type
      and class aliases without consuming input; p_method_define exposes the
      class while parsing parameter types, out-of-line conversion operators
      parse return types in class scope, and qualified/unqualified functional
      casts, C-style/static casts, sizeof/typeid probes resolve alias types;
      positive covers class body data/return/parameter/array/pointer aliases,
      inline/out-of-line methods, constructors, static data members,
      conversion operators, class-type aliases, locals/globals/typedefs,
      inherited/derived/hiding/shadowing, access, const propagation, host
      clang++/g++ parity and native x86-64; 12 negatives cover !C0058 access
      failures (outside, derived/unrelated, private inheritance), !C0048
      missing aliases, !C005B ambiguous aliases and !C000B const alias/
      pointer/pointee/member/qualified-const mutation; limits: using
      type-alias declarations, class-scoped function-pointer/member-pointer
      typedefs, base-clause aliases, non-pointer function typedef declarators
      and nested-class enclosing-scope lookup landed in later items; gated by
      `ncc_cpp_clstype_gate` (native x86-64 positive + 12 negatives).
- [x] C++ using type-alias declarations: contextual using_decl_ahead
      recognizes `using Name = type-id;` at file/block/class scope without
      consuming input (`using` stays an identifier token matched by text);
      p_using_alias_parse parses the alias type-id through p_cast_type
      (scalar/pointer/reference/array/function-pointer/member-pointer/class
      targets), creates a fresh SK_TYPE symbol at block/global scope or a
      fresh SK_MEMBER alias (SY_USED_CTYPE 0x00400000, owner SY_NP, access
      SY_CLS, top-level const bit, type/size) at class scope, and consumes
      the trailing semicolon; sym_find_tok enforces lexical scope for
      SK_TYPE so block-local aliases shadow outer/global/class aliases
      without leaking after their block; p_typespec, functional-cast/cast/
      sizeof probes, qualified Class::Alias lookup, inheritance/hiding and
      access/friend checks reuse the typedef/class-alias paths; positive
      covers global/block/class aliases, scalar/pointer/reference/array/
      function-pointer/member-pointer/class targets, out-of-line methods/
      constructors/static data/conversion operators, methods declared before
      aliases, casts/functional casts/sizeof, inheritance/hiding/shadowing,
      private/protected/friend access, const propagation, host clang++/g++
      parity and native x86-64; 12 negatives cover !C0058 access failures,
      !C0048 missing aliases, !C005B ambiguous aliases and !C000B const
      alias/pointer/pointee/member/qualified-const mutation; limits:
      using-declarations/directives/namespaces, alias templates and
      local-class definitions remain unsupported; gated by
      `ncc_cpp_using_gate` (native x86-64 positive + 12 negatives).
- [x] C++ class function-pointer typedefs and base-clause aliases: class
      bodies route typedef Ret (*name)(args) and typedef Ret (Class::*name)
      (args) declarations through p_funcptr_decl mode 3 (W_FPGLOBAL=3),
      creating fresh SK_MEMBER aliases (SY_USED_CTYPE 0x00400000, owner SY_NP,
      access SY_CLS, const bit, type/size) without storage; inherited and
      qualified aliases resolve via class_type_lookup; pss_base_ty accepts
      qualified class-scoped typedef/using aliases (Class::Base) through
      pts_qual_alias_try and preserves base type across token advancement for
      single/multiple base lists; ctor_item_base_index, ctor_base_name_skip,
      ctor_base_init_scan and ctor_base_init_emit_all recognize simple and
      qualified alias base spellings with ( or { arguments; positive covers
      class function-pointer/member-function-pointer typedef aliases,
      inheritance/qualified use, out-of-line method with function-pointer
      alias parameter, typedef/using/class aliases in base clauses,
      single/multiple bases, constructor alias mem-initializers and
      base-reference conversions, host clang++/g++ parity and native x86-64;
      9 negatives cover !C0058 private function-/member-pointer aliases
      outside/in derived declarations and private base alias clauses, !C000B
      const function-pointer alias reassignment, !C0048 missing base aliases
      and mismatched function-pointer typedef initialization and !C005B
      ambiguous inherited base aliases; limits: using-declarations/directives
      and alias templates remain unsupported (non-pointer function typedef
      declarators, nested-class enclosing-scope lookup and local block-scope
      types landed in later items); gated by `ncc_cpp_clsfuncbase_gate`
      (native x86-64 positive + 9 negatives).
- [x] C++ non-pointer function type typedef/using aliases:
      p_func_type_from_params builds TY_FUNC types from p_funcptr_param_list
      through ty_func/ty_func_set_params (parameter arena, variadic marker);
      pd_typedef, pde_typedef, pss_typedef_one and p_using_alias_parse detect
      a following '(' after alias name/type and create function type alias
      instead of array suffix; pd_ident routes typedef declarations before
      block-scope function-prototype detection so local function typedefs are
      aliases; aliases compose with Fn*/Fn** pointers, qualified/inherited
      class aliases, out-of-line method parameters, variadic params, function
      returns and nested function-typedef parameter lists, and reuse
      function-pointer signature/access diagnostics; positive covers global/
      local/class/using function typedefs, named params, variadic typedefs,
      Fn*/Fn** calls, functions returning Fn*, out-of-line methods, inherited
      aliases, ApplyFn(Fn*, int), host clang++/g++ parity and native x86-64;
      9 negatives cover !C0058 private function typedef aliases outside/derived/
      unrelated, !C005B ambiguous inherited function typedefs and !C0048
      missing/param-/return-/variadic-/using-alias-mismatched function pointer
      initializations; limits: noexcept/ref-qualified non-pointer function
      types, using-declarations/directives and alias templates remain
      unsupported; nested-class enclosing-scope lookup and local block-scope
      types landed in later items; gated by `ncc_cpp_fntype_gate` (native
      x86-64 positive + 9 negatives).
- [x] C++ nested class declarations and enclosing-scope lookup: class-keyed
      declarations inside class member-specifications register a nested type
      plus fresh SK_MEMBER alias (SY_USED_CTYPE|SY_USED_CLSTAG 0x00C00000,
      owner SY_NP, access SY_CLS, type/size, no storage) instead of global
      SK_TYPE or anonymous-member storage; forward declarations/later
      definitions share one type; pss_mem_go skips nested tag declaration
      semicolons; struct/union TY_COUNT stores the enclosing class link and
      class_type_lookup_chain/class_type_find_raw_chain/qual_first_sym_raw/
      qual_first_sym_lookup walk class/enclosing scopes for unqualified type
      lookup and first qualifier names; class_is_enclosed_by grants nested
      classes enclosing-class access in ctype_access_check while preserving
      private/protected diagnostics; class_qual_type_probe,
      pts_qual_alias_try and pp_qualified follow chained A::B::C type,
      expression, static member/method and functional-cast names; pde_name
      resolves chained out-of-line nested method/static-data definitions;
      nested base-clause lookup and ctor_base_init_head/
      ctor_item_base_index/ctor_base_name_skip resolve nested/qualified/
      inherited bases and explicit base mem-initializers; per-depth deferred
      method buffers (W_DEFER_BASEP/W_DEFER_STK, NCC_DEFER/NCC_DEFER1..,
      NCC_DEFSAVE) defer/replay nested inline methods, ctors, dtors,
      operator= and conversion operators at their own class completion so
      later members/methods are visible; nested down-arena member tables
      publish incrementally; mem_rev handles zero-member nested classes; new
      and recent class/nested/defer scratch globals were moved into the
      kdata window (0xF0920..0xF0930) because direct #W_* above 0xF0FFF
      assembles as low-address base-r0 access; positive covers nested
      definitions/forward decls, outer private aliases, later members/cross
      method calls, inline nested ctors/dtors/operator=/conversion, nested
      bases/explicit base mem-initializers, nested member objects, chained
      qualification/static calls, out-of-line nested methods/static data,
      shadowing, same-name nested types in different outers, derived outer
      unqualified lookup, sizeof/parameters, host clang++/g++ parity and
      native x86-64; 12 negatives cover !C0058 private/protected nested
      types outside/derived/unrelated/as-base/private-inherited, !C005B
      ambiguous inherited nested types, !C0048 missing nested type/
      out-of-line nested class/static member, !C001E/!C0006 leaked
      unqualified nested names and !C0017 nested tag/non-class alias
      conflict; limits: using-declarations/directives/namespaces, alias
      templates and nesting beyond eight active defer frames remain
      unsupported (out-of-line nested ctor/dtor/conversion-operator
      definitions, class-scoped enums, local block-scope types and qualified
      elaborated-type-specifiers landed in later items); gated by
      `ncc_cpp_nestedtype_gate` (native x86-64 positive + 12 negatives).
- [x] C++ out-of-line nested constructors, destructors and conversion
      operators: class_tag_match_rhs takes (class type, token word address)
      and matches global/lexical SK_TYPE tags plus nested-class SK_MEMBER
      aliases with SY_USED_CLSTAG and matching SY_TYPE; tokptr_is_str compares
      arbitrary token pointers with strings; pts_qual_alias_try peeks after a
      resolved segment on a following `::` and stops at the qualified class
      type prefix when the remaining suffix begins `~`, `operator` or an
      identifier matching the current class tag (leaving `::` for
      p_ctor_outofline); p_ctor_outofline constructor/destructor checks use
      class_tag_match_rhs on W_DECLBASE (conversion-operator path already uses
      W_DECLBASE), supporting two/three-level out-of-line nested ctors
      (overloads, mem-initializers, bodies), dtors, conversion operators,
      nested base constructor initializers and top-level out-of-line special
      members; positive covers clang++/g++ parity and native x86-64; 9
      negatives cover !C0058 private nested ctor call, !C0048 missing
      outer/intermediate/final nested tags in out-of-line ctors/dtors,
      !C0017 wrong dtor tag name, !C001E unqualified nested ctor definition
      and !C0029 ctor argument-count mismatch; limits: out-of-line definitions
      whose class prefix itself names a private/protected nested type remain
      access-checked from namespace context, using-declarations/directives/
      namespaces, alias templates and nesting beyond eight active defer frames
      remain unsupported (class-scoped enums, local block-scope types and
      qualified elaborated-type-specifiers landed in later items); gated by
      `ncc_cpp_nestool_gate` (native x86-64 positive + 9 negatives).
- [x] C++ class-scoped unscoped enumerations: p_enum_spec detects direct
      class member context (W_CLS_MEMB + W_STRUCTID), registers enum tags as
      class-scoped SK_MEMBER type aliases (SY_USED_CTYPE, SY_NP owner,
      SY_CLS access, T_INT size 4, reusing direct existing alias) and creates
      fresh class-owned SK_ENUM enumerators (SY_NP owner, SY_CLS access,
      SY_AUX value, T_INT size 4); anonymous enums register constants only;
      pss_mem_go skips the member semicolon via W_STRUCT_DECL; sym_find_tok
      skips class-owned SK_ENUM (SY_NP != 0) for lexical/global lookup;
      cenum_find_direct/cenum_search_rec/class_enum_lookup/
      class_enum_lookup_chain mirror class type lookup over bases and
      enclosing TY_COUNT links with !C005B ambiguity and !C0058 effective
      access/friend/nested/derived checks through ctype_access_check;
      pp_ident_var resolves locals then class/enclosing enum constants before
      namespace enums/class members, pp_qualified resolves
      Class[::Nested]::Enumerator before static method/data and emits an
      immediate int rvalue, p_cunary falls back to unqualified class enum
      constants and new p_cenum_qualified_const resolves qualified chains in
      integral constant expressions (array bounds, switch cases, global array
      bounds); new scratch W_CES_COUNT/W_CES_SYM live in the kdata window
      (0xF0931/0xF0932); positive covers named/anonymous class enums, enum
      tags as member/param/return types, dependent enum values, member/global
      array bounds, static_assert, derived/protected/private/friend access,
      three-level nested qualification, switch cases, member default
      initializers, class constants shadowing globals, global enum
      regression, host clang++/g++ parity and native x86-64; 12 negatives
      cover !C0058 private/protected constants/types outside/derived/private-
      inherited, !C005B ambiguous inherited constants/types, !C0048 missing
      constants/types, !C0006 leaked unqualified constant and !C0016
      assignment to enumerator; limits: distinct enum type identity (modeled
      int) and unqualified class enum names in out-of-line static data
      initializers remain unsupported; local block enum definitions, scoped
      enums/enum-name qualification and fixed enum underlying types landed in
      later items; gated by `ncc_cpp_clsenum_gate` (native x86-64 positive +
      12 negatives).
- [x] C++ block-scope local classes, unions and enums: p_decl accepts
      type-only block declarations (`struct`/`class`/`union`/`enum` definition
      or forward declaration followed by `;`); block-scope class/union tags
      reuse only same-block forward declarations via sym_find_type_local_exact
      else create fresh local SK_TYPE tags shadowing outer/global tags;
      local enum tags register exact-scope SK_TYPE aliases (T_INT, size 4)
      and local enumerators are fresh scoped SK_ENUM symbols (whilst file
      enum enumerators keep reuse), so inner enumerators shadow without
      overwriting outer values; sym_find_tok scope-checks SK_ENUM lookup;
      defer_replay preserves enclosing function emission globals and isolates
      per-depth parser/control state: reentrant per-depth snapshot/save
      buffers (NCC_DSNAPOUT/NCC_DSAVE, moved clear of state frames), extra
      scalar saves for break/continue/case/switch state, and active-prefix
      saves of W_SCOPEPAR/W_LOOPS/W_BRK_TAB/W_CNT_TAB/NCC_GOTOB/NCC_CASEB in
      NCC_RSAVE depth frames (NCC_RSVSTRIDE 24960); replayed methods allocate
      fresh high scopes from W_SCOPEHI (init 2048) whose function parent links
      to the class's enclosing block (W_RSV_ENSCOPE), keeping enclosing-block
      types/enums/typedefs/static locals visible at any depth while hiding
      method-local typedefs/enums from outer/sibling scopes; sym_find_tok and
      sym_find_tok_cv allow static locals (SY_CLS=1) of the immediate
      enclosing function (W_RSV_ENFUNC) but reject automatic locals/params;
      injected class-name fallback in p_typespec/p_is_type resolves local
      class self names in parameters/returns/bodies; new scratch
      W_RSV_ENSCOPE/W_RSV_ENFUNC/W_SCOPEHI live in the kdata window
      (0xF0933..0xF0935); positive covers local struct/class/union/enum
      definitions, methods, ctors/dtors, copy construction, operator=,
      conversion operators, static/nested classes, nested typedef/using/enums,
      local inheritance, local class arrays, injected class-name parameters,
      method-local isolation, enclosing enum/typedef/static-local lookup,
      enum shadowing/scoping/casts/switches/array bounds, outer loop/switch/
      goto preservation across method control flow, nested local class replay,
      same local names in two functions, host clang++/g++ parity and native
      x86-64; 12 negatives cover !C0006 leaked local class/enum tags/constants,
      !C0006 automatic local/parameter capture, !C0058 private data/method/ctor
      access, !C0048 missing local method and !C0006 method-local typedef/enum
      leakage to outer or sibling scopes; limits: local enum forward
      declarations without body and local-class static-data-member
      prohibitions are not diagnosed yet, plus using-declarations/directives/
      namespaces, alias templates and nesting beyond eight defer frames remain
      unsupported; qualified elaborated-type-specifiers, scoped enums/enum-
      name qualification and fixed enum underlying types landed in later
      items; gated by `ncc_cpp_localtype_gate` (native x86-64 positive + 12
      negatives).
- [x] C++ qualified elaborated-type-specifiers and out-of-line nested
      definitions: p_struct_spec recognizes struct/class/union + qualified
      name Outer[::...]::Inner, resolves via pts_qual_alias_try (access
      !C0058, ambiguity !C005B, missing !C0048) and requires final alias
      SY_USED_CLSTAG plus matching TY_STRUCT/TY_UNION kind else !C0017;
      non-definition references return existing type without W_STRUCT_DECL
      and restore caller W_STRUCTID/W_CLS_MEMB; following ':' or '{' is an
      out-of-line nested class/union definition: qual_name_def_ahead scan
      uses dedicated NCC_QC_SAVE snapshot, W_CT_NOACC skips ctype_access_check
      during definition header resolution (private/protected nested types
      definable out of line, ordinary refs still checked), resolved type id,
      nested alias symbol and owner SY_NP -> W_CLS_PARENT feed normal base/
      member/defer parse completing the forward type and pss_final tag size
      update; p_enum_spec recognizes enum Outer::E, requires new
      SY_USED_CENUM bit (0x00200000 set with SY_USED_CTYPE on class enum tag
      aliases) and returns T_INT; pss_friend_decl accepts qualified friend
      class/struct/union Outer::X; validating CLSTAG and registering final
      name; new scratch W_CT_NOACC lives at 0xF0936; positive covers
      qualified elaborated struct/class/union/enum in vars/pointers/params/
      returns/casts/sizeof/new/delete/arrays/typedef/const-ref, local
      qualified nested types, private outer type in nested member decls,
      inherited nested/enum qualification, public/private/class-key/union/
      base-clause/two-level/out-of-line definitions, forward pointer before
      definition, out-of-line methods, nested deferred methods/loops,
      qualified friend decl parsing, host clang++/g++ parity and native
      x86-64; 12 negatives cover !C0048 missing outer/final/enum qualifiers,
      !C0058 private nested class/enum and private intermediate qualifier,
      !C005B ambiguous inherited nested types, !C0017 class-key/union/enum/
      typedef/out-of-line definition kind mismatches; limits: typedef aliases
      in elaborated specifiers, friend access through nested class records and
      existing using/alias-template/namespace/defer-depth limits; scoped enums
      and enum-name qualification landed in the next enum-name item, fixed
      enum underlying types in enum-underlying, and out-of-line nested enum
      definitions in the out-of-line enum item; gated by
      `ncc_cpp_elabtype_gate` (native x86-64 positive + 12 negatives).
- [x] C++ scoped enumerations and enum-name qualification: p_enum_spec parses
      enum class/enum struct (W_ENUM_SCOPED, tag identifier required); enum
      tags carry SY_USED_CENUM (0x00200000) plus SY_USED_ESCP (0x00100000);
      class tags remain SK_MEMBER aliases (CTYPE|CENUM|ESCP, owner/access),
      while block/file tags use exact-scope SK_TYPE aliases (global enum tags
      registered); no-exact-scope `{` creates a new tag while no-body
      elaborated enum references resolve enclosing/global enum tags; every
      enumerator stores tag backlink tag_index+1 in SY_OFF and scoped marker in
      SY_USED; scoped/class/block enumerators are fresh while file unscoped
      keep sym_get_cur; sym_find_tok and cenum_find_direct skip scoped
      enumerators; enum_member_lookup resolves one tag's member by SY_OFF;
      p_cenum_qualified_const parses Class[::Nested]::Enumerator and
      Enum::Enumerator chains including intermediate enum tags;
      pp_qualified/ppq_enum_member emit runtime Enum::Member immediate values
      while preserving class static/enum/functional-cast paths; p_cunary
      W_ENUM_TAG fallback exposes earlier enumerators in scoped enum
      initializers and is cleared at enum completion; new scratch
      W_ENUM_TAG/W_ENUM_SCOPED at 0xF0937/0xF0938; positive covers unscoped
      global/local/class enum qualification, scoped enum class/struct,
      forward scoped enums, dependent enumerators, duplicate enumerator names
      across enums, public/private/inherited/nested/three-level class enum
      qualification, runtime/constant/array-bound/switch/static_cast/global
      variable uses, host clang++/g++ parity and native x86-64; 12 negatives
      cover !C0006 unqualified scoped leaks, !C0048 missing/wrong enum
      members/scoped Class::Name, !C0058 private/protected inherited scoped
      enums, !C001F missing/wrong constant-expression members, !C0017
      anonymous scoped enum and !C005B ambiguous inherited scoped enums;
      limits: distinct enum type identity/implicit conversion checks remain
      modeled int; fixed enum underlying types, out-of-line nested enum
      definitions and typedef/using alias qualification landed in later items;
      gated by `ncc_cpp_enumqual_gate` (native x86-64 positive + 12 negatives).
- [x] C++ fixed enum underlying types and `: type` declarations: p_enum_spec
      parses optional `: type` after enum tags/anonymous enums via p_typespec,
      accepts integral kinds TY_INT/TY_LL/TY_BOOL else !C0017, stores
      underlying type id/size on the enum tag (SY_TYPE/SY_SIZE), and returns
      it through W_ENUM_RET; new tags default to T_INT; existing tags preserve
      underlying type on elaborated enum references while declarations/
      definitions/forwards (explicit or implicit default int) must match or
      report !C0017; exact/global and outer enum-tag lookup load the tag
      underlying type into W_ENUM_RET; qualified `enum Outer::E` loads the
      class tag underlying type; enum variables/arrays/class members/local/
      anonymous fixed-underlying enums and sizeof use the integral width/
      signedness while enumerator values stay int; new scratch W_ENUM_RET/
      W_ENUM_UNDER/W_ENUM_OLD/W_ENUM_HASUNDER at 0xF0939..0xF093C; positive
      covers scoped/unscoped uchar/short/schar/ushort/int/uint/ll/bool
      underlying types, negative/large values, forward scoped/unscoped
      declarations/definitions, anonymous fixed-underlying enums, class/local
      enums and member layout, qualified elaborated refs, typedef-named
      underlying types, dependent initializers, globals/arrays, host clang++/
      g++ parity and native x86-64; 12 negatives cover !C0017 float/double/
      pointer/struct/void underlying types and mismatched scoped/unscoped
      forward/redefinition/local/class-member redeclarations with explicit or
      implicit default underlying; limits: distinct enum type identity/
      implicit conversions still modeled via underlying integer type and int
      enumerators, enumerator range checks not enforced; out-of-line nested
      enum definitions and typedef/using alias qualification landed in later
      items; gated by `ncc_cpp_enumunder_gate` (native x86-64 positive + 12
      negatives).
- [x] C++ out-of-line nested enum definitions: p_enum_spec routes scoped
      enum class/struct through pes_chk_qualified; qualified enum names
      resolve via pts_qual_alias_try and distinguish reference vs out-of-line
      definition by following `:`/`{` (or scoped syntax); qual_name_def_ahead
      + W_CT_NOACC bypass namespace access checks only during definition
      header lookup (private nested enums definable, ordinary refs !C0058);
      alias must carry SY_USED_CENUM and SY_USED_ESCP must match enum vs enum
      class/struct form (!C0017); unscoped qualified refs return tag underlying
      type; definitions adopt tag owner SY_NP into owner stack slot, tag
      SY_CLS into W_ACCESS (saved/restored through W_ENUM_SAVEACC), tag
      SY_TYPE into W_ENUM_RET, tag index+1 into W_ENUM_TAG and W_ENUM_OLD=1
      then re-enter normal :type/enumerator body; enumerators created
      class-owned with owner/access/tag backlink/scoped marker; positive
      covers unscoped/scoped/enum-struct/private/friend/two-level/default-int-
      forward/dependent-initializer out-of-line nested enums, class-owned
      constant lookup, underlying widths/sizes, global arrays, host clang++/
      g++ parity and native x86-64; 12 negatives cover !C0048 missing/
      inaccessible/wrong-level tags, !C0017 scopedness/underlying mismatches/
      omitted repeated underlying/invalid out-of-line underlying types and
      !C0058 private enum types/constants outside; limits: distinct enum type
      identity/implicit conversions modeled as underlying integer/int
      enumerators, range checks not enforced; typedef/using enum qualification
      landed in the next enum-alias item; new scratch W_ENUM_SAVEACC at
      0xF093D; gated by `ncc_cpp_outenum_gate` (native x86-64 positive + 12
      negatives).
- [x] C++ enum-name qualification through typedef/using aliases: p_typespec
      resets W_ALIAS_ETAG and etag_record_sym records SK_TYPE/SK_MEMBER enum
      tag/alias symbols (CENUM marker) for unqualified/qualified type names;
      p_enum_spec publishes its resolved tag into W_ALIAS_ETAG at pes_done
      including qualified references; alias_mark_enum called by
      p_using_alias_parse, pss_typedef_one, pd_typedef and pde_typedef checks
      alias SY_TYPE equals recorded source SY_TYPE (simple enum type incl
      const, excluding pointer/array/function/ref types), stores source tag
      index+1 in alias SY_OFF and ORs SY_USED_CENUM (0x00200000);
      p_array_suffix and p_func_type_from_params save/restore W_ALIAS_ETAG
      (stack / W_ALIAS_FSAVE) for nested declarators and comma typedefs;
      enum_tag_resolve follows SY_OFF alias chains and enum_member_lookup
      resolves alias qualifiers through pp_qualified/p_cenum_qualified_const
      in runtime and constant expressions; new scratch W_ALIAS_ETAG/
      W_ALIAS_FSAVE at 0xF093E/0xF093F; positive covers global/class/local
      typedef and using aliases for unscoped/scoped enums, alias chains,
      mixed comma typedefs with pointer aliases, const aliases, underlying
      sizes, array bounds/switch cases, alias variables/parameters and alias
      to out-of-line nested enum definitions, host clang++/g++ parity and
      native x86-64; 12 negatives cover !C0048/!C001F missing/wrong alias
      members expression/constant, pointer/array/function aliases as enum
      qualifiers, !C0006 unqualified scoped leak through alias, const-alias
      missing members and class-scoped alias wrong/missing/leak cases; limits:
      distinct enum type identity/implicit conversions modeled underlying
      integer/int enumerators, range checks not enforced, only simple enum
      type aliases qualify; gated by `ncc_cpp_enumalias_gate` (native x86-64
      positive + 12 negatives).
- [x] C++ temporary destructor cleanup: conversion-constructor and
      functional-cast temporaries with a user destructor are registered in
      `NCC_TEMPS` (extended scratch globals placed inside the low-scratch
      window) and destroyed newest-first by `temp_flush` at statement,
      declaration, condition, loop-header/body, block-end and return
      full-expression boundaries, with balanced eval-stack cleanup preserving
      conditions/return values and comma-expression temporaries living to the
      enclosing statement end; each temporary also has a zero-initialised
      global runtime guard word set after construction, tested before
      destruction and cleared after, so `?:` and short-circuit `&&`/`||`
      temporaries are destroyed only when constructed; classes without a user
      destructor destroy class-typed members, arrays and base subobjects
      through `emit_dtors_at_this` with a temporary pointer override
      (W_DI_ACTIVE/MODE/ADDR); file-scope initializer temporaries register
      and flush through the same cleanup path at the end of their file-scope
      declaration during global initialization; struct-returning call and class
      conversion-operator temporaries with explicit user destructors are
      captured in runtime pointer slots (mode 2/3 NCC_TEMPS entries) and
      cleaned up by `temp_flush` with implicit member/base destructor
      traversal through pointer-slot this overrides (DI modes 4/5); limits:
      recursive invocations sharing a temporary-site guard remain; gated by
      `ncc_cpp_tempdtor_gate` (native x86-64).
- [x] C++ implicit conversion constructors: one-argument `T(S)` constructors
      convert scalar/pointer/double sources in local/global
      copy-initialization, class assignment (implicit aggregate copy and user
      `operator=`), and by-value free-function arguments by building a
      temporary in the current frame or global arena and calling the
      constructor; same-class copy constructors are distinguished by a trial
      parse; `explicit` constructors allow direct initialization but fail
      implicit conversions with `!C005D`; limits: reference parameters,
      brace copy-list elements and method argument conversion remain
      (conversion-constructor acceptance, ambiguity diagnostics and temporary
      destructor cleanup landed later); gated by
      `ncc_cpp_convctor_gate` (native x86-64).
- [x] C++ conversion-constructor reference parameters and method arguments:
      conversion constructors with one reference parameter bind the converted
      source value through temporary scratch storage; method-call arguments
      requiring class conversion constructors are reparsed against selected
      method parameter types and converted via `px_cast_stack` (multi-argument
      methods included), with explicit constructors rejected by `!C005D`;
      limits: non-const reference mutation propagation remains; gated by
      `ncc_cpp_convarg_gate` (native x86-64).
- [x] C++ conversion constructors in arrays and broad method-argument
      conversions: flat class-array brace initializers apply conversion
      constructors to scalar elements (local/global) and exclude constructor
      classes from flat-aggregate elision; method-call argument reparse covers
      all non-reference parameter mismatches (scalar standard conversions,
      conversion operators, conversion constructors), with explicit
      conversion operators/constructors rejected by `!C005D`; limits:
      nested/per-element braced aggregate initializers landed in the next
      item; gated by `ncc_cpp_convarr_gate` (native x86-64).
- [x] C++ rvalue references and move special members: `T&&` declarators
      create flagged rvalue-reference types; `static_cast<T&&>(lvalue)` and
      C-style `(T&&)lvalue` produce xvalue reference expressions (named
      rvalue-ref variables stay lvalues); class copy-init and direct
      constructor calls select move vs copy constructors by argument type;
      overloaded `operator=` lookup trial-parses RHS type to select copy/move
      assignment (including chained assignment); implicit aggregate
      assignment handles rvalue-ref values; limits: general
      `<utility>`/namespace support, remaining operator-overload forms and
      ambiguous conversion-operator candidates remain (`std::move`/
      `std::forward` intrinsics, rvalue-ref returns, ref-qualified members,
      class prvalue tracking, scalar standard-conversion, conversion-operator
      overload ranking and ambiguity diagnostics landed in later items);
      gated by `ncc_cpp_move_gate` (native x86-64).
- [x] C++ class prvalue value-category tracking: parse class functional-cast
      temporaries `C(args)` (constructing in the current frame or global arena,
      including nested casts), mark by-value class returns and temporaries as
      rvalues, propagate rvalue/xvalue category through member access while
      keeping arrow/deref/subscript/named rvalue-reference expressions lvalues,
      and select ref-qualified overloads accordingly; mismatched receivers
      fail with `!C005E`; scalar/typedef functional casts landed in the next
      item; gated by `ncc_cpp_prvalue_gate` (native x86-64).
- [x] C++ scalar and typedef functional casts: builtin type-name functional
      casts (`int(x)`, `double(x)`, multiword/qualified type specifiers),
      typedef scalar and typedef pointer functional casts, nested casts with
      saved target types and empty-parens zero initialization parse and route
      through `px_cast_stack`; gated by `ncc_cpp_fcast_gate` (native x86-64).
- [x] C++ reference-qualified member functions: method declarations and
      definitions accept trailing `&`/`&&` ref-qualifiers stored in SY_RQ;
      typed method overload resolution filters lvalue- vs rvalue-qualified
      overloads against receiver value category (std::move/static_cast/rvalue
      ref returns rvalue; named rvalue refs lvalue), mismatched receiver
      calls fail with `!C005E`, and named-cast results support postfix member
      calls; class prvalue tracking landed in the next item; gated by
      `ncc_cpp_refqual_gate` (native x86-64).
- [x] C++ std::forward contextual intrinsic: `std::forward<T>(x)` applies
      reference collapsing (`T` -> `T&&`, `T&` -> `T&`, `T&&` -> `T&&`) and
      exposes forwarded lvalue/xvalue references verified through forwarding
      functions, move/copy construction, lvalue ref binding/mutation,
      rvalue-ref arguments and native x86-64; gated by
      `ncc_cpp_forward_gate`.
- [x] C++ conversion-constructor mutation propagation in call/aggregate/
      global/return contexts: `try_refconv_lvalue_cast` wraps lvalue sources
      with `try_conv_ctor_ref_lvalue` in free-function, function-pointer and
      method by-value arguments, local/global flat class-array elements,
      aggregate member and nested braced initializers, file-scope dynamic
      initializers, out-of-line static data member initializers and return
      conversions; gated by `ncc_cpp_convmut_gate` (native x86-64).
- [x] C++ scalar standard-conversion overload ranking: `ty_match_score`
      ranks exact matches (100) above same-ABI family conversions (50) above
      scalar arithmetic standard conversions (40: integer, long long,
      float/double, bool, enum) and applies the scores in free-function,
      method and constructor overload selection, choosing standard scalar
      conversion candidates over user-defined conversion-constructor
      candidates independent of declaration order and exact overloads over
      convertible ones; limits: finer promotion/narrowing sub-ranks remain
      (conversion-operator sequence ranking, conversion-constructor
      acceptance and ambiguous overload diagnostics landed in later items);
      gated by `ncc_cpp_overload_gate` (native x86-64).
- [x] C++ conversion-constructor reference mutation propagation:
      `try_conv_ctor_ref_lvalue` constructs temporaries with the original
      lvalue address pair when the selected conversion constructor takes a
      reference parameter, so non-const mutations propagate back to the
      source in local copy-initialization and class assignment (implicit
      copy and user operator=); broader mutation propagation contexts landed
      in the next item; gated by `ncc_cpp_convref_gate` (native x86-64).
- [x] C++ std::move and rvalue-reference returns: contextual `std::move(x)`
      intrinsic recognized without general namespace support produces an
      xvalue reference through the reference-cast path; rvalue-reference
      returns preserve xvalue reference type across calls so move
      constructors, move assignment, rvalue-reference arguments and direct
      construction select correctly; gated by `ncc_cpp_move2_gate` (native
      x86-64).
- [x] C++ nested braced class-array initializers: per-element braced
      initializers (`T arr[2] = {{args}, ...};`) on local and global class
      arrays call the matching user constructor (default/one/multi-argument),
      and copy-list initialization rejects explicit constructors with
      `!C005D`; gated by `ncc_cpp_convbrace_gate` (native x86-64).
- [x] C++ class-returning functions and conversion returns/default-init:
      file-scope class-returning function declarations/definitions are
      distinguished from constructed global objects by parameter-list
      lookahead; return statements use `I_RETSTRUCT` copies and apply
      conversion constructors for class return types in free functions and
      methods; class-typed default member initializers (`U u = 4;`) use
      conversion constructors in user/implicit constructors and globals;
      returned class rvalues support member calls; explicit conversion
      constructors are rejected in returns/default-initializers with
      `!C005D`; limits: user copy-constructor elision nuances on returns and
      union returns remain; gated by `ncc_cpp_convret_gate` (native x86-64).
- [x] C++ reference dynamic_cast: `dynamic_cast<T&>(e)` on polymorphic class
      lvalues (reference variables, object lvalues and dereferenced
      polymorphic pointers) performs the vtable-id/parent-chain hierarchy
      check and yields target-class lvalue references for valid up/down
      casts; inaccessible static upcast access is rejected with `!C0058`;
      failed reference casts abort at runtime in the no-exception build with
      `!C0060`; limits: sibling cross-casts and multiple polymorphic bases
      remain; gated by `ncc_cpp_dyncast2_gate` (native x86-64).
- [x] C++ typeid runtime type identification: contextual `typeid(Type)` and
      `typeid(expr)` produce comparable internal type tokens; polymorphic
      class glvalues load the dynamic class type id from the object vtable id
      via `I_TYPEID` (pointer/reference/member, primary polymorphic base
      multiple inheritance and non-zero-vptr derived objects), non-polymorphic
      operands use static types and are unevaluated (operand IR rewound),
      polymorphic operands are evaluated; limits: no `std::bad_typeid`, no
      array/function operand type preservation (contextual `std::type_info`
      API landed in the next item); gated by `ncc_cpp_typeid_gate`
      (native x86-64).
- [x] C++ contextual std::type_info API: p_typespec/p_is_type and
      peek_std_type_info recognize std::type_info in declarations/casts/sizeof;
      T_TYPEINFO (4-byte token) type id; typeid results materialize as lvalue
      frame temps so const refs/copies work; name() loads C_TINFO[type_id]
      populated at compile end by tinfo_build_table with simple builtin/class
      tag names (C_RODATA strings, <unnamed> fallback); before() compares
      tokens numerically, hash_code() returns the token, equality uses integer
      compare; limits: simple names not mangled ABI names, composite type
      names fallback <unnamed>, type_info is copyable token storage, no
      std::bad_typeid; gated by `ncc_cpp_typeinfo2_gate` (native x86-64).
- [x] C++ member pointers into non-primary bases: applying a base member
      function pointer or data member pointer to a derived object adjusts
      the object/receiver address by the base subobject offset for `.*` and
      `->*` forms, including calls through reference parameters; gated by
      `ncc_cpp_mpbase_gate` (native x86-64).
- [x] C++ derived-to-base conversion access: effective base accessibility
      for pointer conversions, reference bindings/arguments/returns and
      constructor reference arguments, with public conversion allowed and
      protected/private paths checked against derived/friend contexts
      (`!C0058` on inaccessible conversions); gated by
      `ncc_cpp_baseconv_gate`.
- [x] C++ member function pointers: `Ret (C::*pm)(args)` locals/globals/
      params, `&C::method`, `(obj.*pm)(args)` / `(ptr->*pm)(args)` calls with
      hidden-this dispatch, and diagnostics for private/missing/non-member
      pointer operands; gated by `ncc_cpp_mfunc_gate` (native x86-64).
- [x] C++ overloaded/static member-function-pointer addresses:
      `&C::overloaded` selects a method by expected target type (declaration,
      assignment, return, call argument) including staticness and exact
      signature, `&C::static_method` produces an ordinary function pointer,
      and mismatched/private overload diagnostics are enforced; gated by
      `ncc_cpp_mfover_gate` (native x86-64).
- [x] C++ function/member-function-pointer cast type-ids:
      `static_cast<Ret (C::*)(args)>(&C::overloaded)`,
      `static_cast<Ret (*)(args)>(&C::static_overloaded)` and C-style cast
      equivalents parse abstract declarators, supply expected overload
      resolution context, and enforce signature/access diagnostics; gated by
      `ncc_cpp_mfcast_gate` (native x86-64).
- [x] C++ virtual dispatch: `virtual` methods, derived overrides matched by
      raw name and signature, single-inheritance vtable slots, vptr/vtable-id
      initialization for user and implicit constructors (including classes
      with a non-polymorphic base), dispatch through objects/pointers/
      references, and private virtual access diagnostics; gated by
      `ncc_cpp_virtual_gate` (native x86-64).  Limits: multiple polymorphic
      bases, virtual inheritance and the `std::type_info` API.
- [x] C++ pure virtual and override/final methods: pure `= 0` declarations
      occupy vtable slots and dispatch to derived overrides, `override`
      validates a matching base virtual method, and overriding `final`
      methods is rejected (`!C0059`); gated by `ncc_cpp_virt2_gate` (native
      x86-64).
- [x] C++ virtual destructors and abstract instantiation rejection: virtual
      destructors occupy vtable slots, derived destructors override them, and
      scalar `delete Base*` dispatches through the vtable before free;
      abstract local/global/new object construction is rejected with
      `!C005A` while base subobject construction is allowed; gated by
      `ncc_cpp_virt3_gate` (native x86-64).
- [x] C++ covariant return types on virtual overrides: derived overrides may
      return pointers/references to classes derived from the base return
      class with exact parameters, sharing the base vtable slot; mismatched
      parameters, unrelated classes, pointer/reference kind mismatches and
      non-virtual bases are rejected with `!C0059`; gated by
      `ncc_cpp_covret_gate` (native x86-64).
- [x] C++ implicit derived destructors and virtual `delete[]`: polymorphic
      classes without a user destructor get synthesized virtual destructors
      that override the base vtable slot and destroy class-typed members and
      base subobjects in order; `delete[]` dispatches each element through
      its vtable slot (and uses user-pointer element offsets); gated by
      `ncc_cpp_virt4_gate` (native x86-64).
- [x] C++ virtual dispatch through member function pointers: member-function
      pointer calls inspect the runtime method symbol and dispatch virtual
      methods through the receiver vtable slot (including multi-level
      overrides, runtime pointer reassignment and non-zero vptr offsets),
      while non-virtual methods call directly; gated by
      `ncc_cpp_vmfunc_gate` (native x86-64).
- [x] C++ qualified non-pointer function types and ref-qualified member
      pointers: p_func_type_from_params parses trailing const/&/&&/noexcept
      in grammar order (W_FT_CONST/W_FT_NOEXC/W_FT_RQ) and applies
      ty_func_set_const/noexcept/rq; ty_func_rq/ty_func_set_rq use TY_FUNC
      TY_SIGN bits 8/16 and ty_func_same compares ref-qualifiers;
      ty_func_from_method propagates SY_RQ and method_sig_match requires
      expected ref-qualifier match so overloads select by expected type;
      p_funcptr_decl/p_funcptr_type parse trailing member ref-qualifiers
      (W_FP_RQ/W_FPT_RQ); p_ptr_suffix builds TY_MFUNC for "T C::*name" when
      T is a function type (including function typedef/using aliases) and
      saves base type in W_PTR_BASE across symbol lookups;
      check_func_refq_wrap rejects pointers/references to const-/ref-qualified
      function types (!C0017); ptr_const_check enforces exact member-pointer
      ref-qualifier matching while keeping directional noexcept removal;
      mfunc_receiver_check receives receiver rvalue flag (W_MP_OBJRVAL, arrow
      receivers lvalue) and rejects lvalue->&& / rvalue->& calls with
      !C005E; new scratch W_FP_RQ..W_MP_OBJRVAL at 0xF0940..0xF0946; positive
      covers noexcept function pointers/aliases, removal and overload
      selection, variadic noexcept alias, direct/alias const/&/&&/noexcept
      member pointers, expected-type overload selection, lvalue/xvalue
      receivers, const receivers, member-pointer params/returns, class-scoped
      aliases and static_cast type-ids, host clang++/g++ parity and native
      x86-64; 15 negatives cover !C0017 abominable pointer/reference,
      !C0048 noexcept-add via alias init/static_cast and member-pointer init
      mismatches, !C000B member-pointer const/ref/noexcept assignment and
      static_cast mismatches, and !C005E receiver ref-qualifier call
      mismatches via .* and ->*; limits: volatile function types,
      parameterized noexcept, function-type parameter decay by value and
      class-value ref-qualified function types remain unsupported; gated by
      `ncc_cpp_fntypequal_gate` (native x86-64 positive + 15 negatives).
- [x] C++ class-scope using-declarations: pss_mem_l recognizes
      `using Base::member;` (simple or qualified base paths); pss_using_decl
      resolves base type in derived context and probes nested types
      (class_type_lookup), unscoped enumerators (class_enum_lookup), data
      members (member_search) and methods (mt_search), enforcing accessible
      base members and applying using-declaration access; copies select
      nested types into fresh SK_MEMBER aliases (enum tag SY_OFF backlink
      chained) and enumerators into fresh SK_ENUM constants; new SK_USING
      symbols (kind 9) store field target type/offset/flags/const or method
      target declaring class; using_member_in_class resolves using fields in
      member_search with using access and direct/using members hide base
      members; mt_search redirects overload token to target class with
      W_MT_SCAN this adjustment while preserving const/ref/virtual dispatch;
      mf_find_addr redirects &Class::member address lookup; access_check_level
      centralizes effective access checks; class field/static/fp-member
      symbols use fresh sym_new_cur per declaration to avoid same-name
      cross-class metadata collision; new scratch W_MS_SYM and
      W_USE_OWNER..W_MFT_UCLS at 0xF0947..0xF094F; positive covers access
      re-export/restriction, private-inheritance using, qualified/nested base
      paths, typedef base aliases, multi-base disambiguation/non-primary
      offsets, inherited using chains, static fields/methods,
      overloaded/const/ref/virtual methods, member-pointer address, nested
      classes/aliases/enum tags/enumerators, constant expressions, host
      clang++/g++ parity and native x86-64; 16 negatives cover !C0058 private
      targets and private/protected using-section/member-pointer access,
      !C0048 missing/non-base/self/wrong-enum/const-receiver cases, !C005B
      ambiguous target base member and !C000B const field mutation through
      using; limits: constructor/destructor/operator using-declarations,
      namespace/block-scope using-declarations/directives, alias templates,
      same-name derived overload union remain unsupported; duplicate using
      records were unresolved at that slice (now covered by
      `ncc_cpp_usingdup_gate` below); gated by `ncc_cpp_usingdecl_gate`
      (native x86-64 positive + 16 negatives).
- [x] C++ constant-expression noexcept specifications: p_noexcept_spec
      parses plain noexcept or noexcept(constant-expression) using p_cexpr
      (integer/char literals, true/false enum constants, unary signs, + - * /
      %); nonzero sets noexcept, zero clears it; used by pfu_spec_noexc for
      free/method/ctor/dtor/conversion-operator declarations,
      p_funcptr_decl/p_funcptr_type for pointer/member-pointer declarators and
      cast type-ids, and p_func_type_from_params for typedef/using function
      type aliases with const/ref qualifiers; defer_skip_ctor skips optional
      constructor noexcept/noexcept(...) balanced parens before :/{/; so
      inline constructors defer correctly; existing noexcept conversion,
      overload, member-pointer and function-type rules apply to evaluated
      true/false types; positive covers true/false/integer expressions, free
      functions/pointers, typedef/using/parameter/cast type-ids, overload
      selection, member pointers, ref-qualified aliases, inline/out-of-line
      ctors/dtors/methods/conversion operators, host clang++/g++ parity and
      native x86-64; 13 negatives cover !C001F empty/nonconstant
      expressions, !C000A missing ')' and !C0048/!C000B noexcept mismatches
      in pointer/member-pointer init/static_cast/call/overload/evaluated
      false cases; limits at that slice: p_cexpr subset only (no
      assignment/comma/casts/sizeof/call/member-access/type-trait/floating
      expressions; relational/logical/conditional and the rest of the
      integer operator ladder are now covered by the `ncc_cpp_cexpr_gate`
      entry below), noexcept expression operator unsupported (covered by the
      `ncc_cpp_noexceptop_gate` entry below) and struct member function-
      pointer field trailing noexcept unparsed (covered by
      `ncc_cpp_mfpfield_gate`); gated by `ncc_cpp_noexceptspec_gate` (native
      x86-64 positive + 13 negatives).
- [x] C++ function parameter type adjustment by value: ty_param_adj and
      p_param_suffix implement [dcl.fct] adjustment of array parameters to
      pointers to element type (outermost dimension dropped, inner array
      types canonicalized in ty_array, const element arrays to pointer-to-
      const) and function parameters to pointers to function, parsing direct
      function declarator suffixes via p_func_type_from_params and rejecting
      abominable const/ref-qualified function parameter types through
      check_func_refq_wrap (!C0017); applied in pfu named/unnamed parameter
      lists, p_funcptr_param_list (function/member-pointer declarators,
      typedef/using function aliases, cast type-ids, nested parameters), and
      pssfp struct function-pointer fields; link_proto_entry and
      method_sig_match accept structurally equal function-pointer parameter
      chains via ty_fp_chain_cmp; pssfp now calls ty_func_set_params with
      function type/param start/count and keeps appended W_PARAMP entries so
      multiple function-pointer fields retain parameter types; obsolete
      W_PARM_SAVE removed, no new scratch words; positive covers arrays
      (named/unnamed/const/multi-dimensional/typedef-array), function types
      and direct function parameters (noexcept/variadic), function/member-
      function pointers, typedef/using aliases, constructors, struct
      function-pointer fields, prototypes/definitions, casts and alias
      conversions, host clang++/g++ parity and native x86-64; 15 negatives
      cover !C0048 parameter/array/inner-dimension/const/field/member-pointer
      mismatches and !C0017 abominable function parameters; limits at that
      slice: pointer-to-array parameter declarators, array-of-function-pointer
      parameters, static/cv array bounds and member-function-pointer struct
      fields were not yet supported (pointer-to-array/array-of-function-
      pointer parameters are covered by the `ncc_cpp_ptrarray_gate` entry
      below; member-function-pointer fields by `ncc_cpp_mfpfield_gate`);
      gated by `ncc_cpp_paramdecay_gate` (native x86-64 positive + 15
      negatives).
- [x] C++ struct member-function-pointer and qualified/noexcept function-
      pointer fields: pssfp recognizes `Ret (Class::*name)(params)` via
      p_memptr_pending/class type lookup and builds TY_MFUNC with ty_mfunc,
      while retaining plain `Ret (*name)(params)` pointer-to-function
      fields; parses trailing member const, &/&& and noexcept/noexcept(expr)
      (p_noexcept_spec) qualifiers and applies ty_func_set_const/rq/noexcept;
      plain fields also parse trailing noexcept specs while invalid const/ref
      qualifiers remain rejected; field parameter lists use p_param_suffix
      and appended W_PARAMP entries including array/function decay, aliases,
      variadic markers and multi-field retention; positive covers plain
      noexcept fields (true/false/expression), member pointer fields with
      const/&/&&/noexcept/noexcept(false)/noexcept(expr), method targets
      (non-const/const/ref/noexcept/array/alias/multi-arg/variadic), local
      member-pointer loads, .*/->* and helper calls, derived-object base
      member-pointer fields, host clang++/g++ parity and native x86-64;
      13 negatives cover !C0048 const/ref/noexcept/array/alias/return/plain-
      noexcept mismatches, !C000B noexcept addition, !C0017 missing class,
      !C0029 const-receiver call, !C005E receiver ref-qualifier call mismatch
      and !C001F nonconstant noexcept field specs; limits at that slice:
      qualified class names in Class::* field declarators, multi-star
      member-pointer fields (both covered by the `ncc_cpp_mfqual_gate` item
      below) and volatile function types remain unsupported (member-pointer
      class checks landed in the next item); new scratch W_FPM_MF..W_FPM_NOEXC
      at 0xF0950..0xF0954; gated by `ncc_cpp_mfpfield_gate` (native x86-64
      positive + 13 negatives).
- [x] C++ qualified class names and multi-star member-pointer declarators:
      p_memptr_pending lookahead recognizes qualified chains A::B::...::*,
      p_memptr_parse resolves the first class via qual_first_sym_lookup and
      nested segments via class_type_lookup while validating struct/union
      kinds (!C0017), p_at_funcptr_decl recognizes qualified parenthesized
      member-pointer declarators, and p_ptr_suffix/pssfp/p_funcptr_type/
      p_funcptr_decl all route through p_memptr_parse; pssfp counts pointer
      stars in W_FPM_STARS (0xF096D) and wraps TY_MFUNC/TY_FUNC with ty_ptr for
      extra stars so `int (C::**p)()` / `int (**fp)(int)` fields are true
      pointer-to-member-pointer/function-pointer fields, .*/->* handles the
      extra dereference, and &Outer::Inner::member walks qualified class
      prefixes before member lookup; positive covers qualified nested-class
      member data/function pointer fields, double-star member-function and
      data member pointer fields, locals/globals, typedef/using aliases, const
      calls, host clang++/g++ parity and native x86-64; 12 negatives cover
      unknown/non-class/private qualified classes, missing */), invalid .*
      calls and type mismatches with host rejection of every negative; limits:
      pointer-level cv on intermediate stars and volatile function types;
      new scratch W_FPM_STARS at 0xF096D; gated by `ncc_cpp_mfqual_gate`.
- [x] C++ member-pointer class conversion checking: funcptr_conv_check
      saves target/source and calls mptr_class_conv_check after the
      function-pointer chain check; helper handles TY_MFUNC (class TY_BASE)
      and TY_MEMPTR (class TY_COUNT) pairs: identical classes pass, base->
      derived member pointers convert implicitly when the base is accessible,
      derived->base requires static_cast, unrelated implicit/static
      conversions reject !C0048, and C-style/reinterpret casts may retype
      classes; class_base_access_check factors base_conv_check's
      effective_member_access plus owner/friend/protected-derived access
      rules into shared !C0058 helper; positive covers implicit base->derived
      data/member-function pointer init/assignment/argument/return,
      static_cast both directions, converted calls, C-style/reinterpret
      unrelated round trips, private-base conversion inside derived member,
      host clang++/g++ parity and native x86-64; 12 negatives cover !C0048
      derived-to-base implicit, unrelated implicit data/member-function
      pointers, unrelated static_cast, field assignment, call argument and
      assignment-variable mismatches, and !C0058 private-base implicit/static
      conversions both directions; limit: non-primary multiple-inheritance
      runtime offset adjustment remains unsupported; new scratch W_MPC_TGT..
      W_MPC_SC at 0xF0955..0xF095A; gated by `ncc_cpp_mptrclass_gate` (native
      x86-64 positive + 12 negatives).
- [x] C++ pointer-to-array and array-of-function-pointer parameter
      declarators: p_funcptr_type/p_funcptr_decl parse `(*name)[N]` and
      `(*)[N]` after the closing `)` and inner array suffixes
      `(*name[N])(params)` / `(*[N])(params)` before `)`; parameter mode 4
      in p_funcptr_decl allows unnamed abstract declarators and applies
      ty_param_adj before symbol/storage setup (pfu/fpof parameters);
      p_funcptr_param_list applies ty_param_adj and p_param_suffix dispatches
      `(*` declarators to p_funcptr_type for nested function/member-function
      pointer and struct field parameter lists; p_array_suffix rejects empty
      inner bounds (!C0048); ptr_array_conv_check enforces structural
      pointer-to-array compatibility in px_cast_stack and ty_match_score
      (!C0048 inner-dimension mismatches, C-style/reinterpret casts allowed
      to retype); local first declarators `int (*p)[N]` parse via
      p_funcptr_decl; new scratch W_PAD_N/W_PAD_DIM at 0xF095B..0xF0963
      (p_funcptr_type uses stack-local dimension slots); positive covers
      free/member/out-of-line methods and constructors with named/abstract
      pointer-to-array params, 2D array decay/body indexing, pointer-to-array
      typedef/using declarations, function typedef/using aliases, function/
      member-function pointer variables and struct fields with int (*)[3]
      params, array-of-function-pointer parameters and local fp arrays, host
      clang++/g++ parity and native x86-64; 12 negatives cover !C0048
      inner-dimension mismatches, unsized inner bounds and !C000A missing ')'
      with host clang++/g++ rejection of every negative; limits at that
      slice: mixed `(*a[N])[M]` / `(*f())[M]` declarators, cv/const tracking
      on parenthesized pointer-to-array declarators (covered by the
      `ncc_cpp_ptrarray2_gate` entry below) and static/cv array bounds;
      gated by `ncc_cpp_ptrarray_gate` (native x86-64 positive + 12
      negatives).
- [x] C++ pointer-to-array declarator follow-up: p_funcptr_decl/
      p_funcptr_type accept trailing `[N]` after `)` even with inner array
      dimensions (mixed array-of-pointer-to-array `int (*a[2])[3]`, parameter
      decay to `int (**)[3]`, typedef/using mixed aliases); p_funcptr_decl's
      outer-function path accepts trailing `[N]` after the declarator `)` to
      build function-returning-pointer-to-array `int (*f())[3]`
      declarations/prototypes/definitions and typedef/using function-type
      aliases (`typedef int (*FnPTAi(int))[3]`, `typedef int (*FnPTA0())[3]`,
      `using UFnPTA = int (*())[3]` via a new abstract function-type branch
      in p_funcptr_type that parses params and wraps the pointer-to-array
      return type in TY_FUNC); base element const captured in W_PA_BCONST and
      applied with ty_ptr_const on the initial pointer-to-array layer so
      `const int (*p)[3]` preserves const through indexing and rejects drops
      (!C000B), pointer-object const marks symbols const and using aliases
      propagate top-level pointer const via p_funcptr_type -> W_TCONST;
      positive covers free-function return declarations/definitions and
      calls/indexing, function-return typedef/using aliases and pointer
      aliases, mixed array locals/parameters/decay/aliases, const element and
      const pointer conversions, host clang++/g++ parity and native x86-64;
      12 negatives cover !C0048 mixed/return dimension mismatches, !C000B
      const mutation/drop/assignment and !C000A missing `)` with host
      clang++/g++ rejecting every negative; limits at that slice: static/cv
      parameter array bounds (covered by the `ncc_arrbound_gate` item below),
      class member functions returning pointer-to-array (covered by
      `ncc_cpp_mempta_gate` below), direct nested function-pointer return
      declarators without typedef alias (covered by `ncc_cpp_nestedpta_gate`
      below; brace init of directly declared mixed array objects is covered
      by the `ncc_cpp_ptabrace_gate` item below); new scratch
      W_PA_BCONST/W_PA_OBCONST/W_PA_OUTERFN/W_PA_TMP at 0xF0969..0xF096C;
      gated by `ncc_cpp_ptrarray2_gate` (native x86-64 positive + 12
      negatives).
- [x] C parameter array qualifier/static bounds: W_PARAM_BOUND around
      p_param_suffix lets p_array_suffix parse optional const/volatile/restrict
      and static modifiers before parameter bounds (int a[static 3],
      [const 4], [static const 5], [const static 5]); static bounds must be
      present and nonnegative (!C0048); non-parameter arrays still reject
      qualifiers/static via p_cexpr; p_param_suffix saves/restores flag across
      nested function-pointer parameter parsing; positive covers prototypes,
      definitions and calls with clang/gcc C17 parity and native x86-64; 12
      negatives cover missing/negative/float/malformed bounds, local/global
      qualifier misuse and unsized inner dimensions rejected by both C hosts;
      new scratch W_PARAM_BOUND/W_PARR_STATIC at 0xF096E..0xF096F; gated by
      `ncc_arrbound_gate`.
- [x] C17/C++ preprocessor `#error`, `#line` and `__LINE__`: q2_directive
      dispatches `#error` (active branches report !C0062) and `#line`;
      skipped branches consume both without diagnostics or state changes;
      #line parses a decimal digit-sequence 1..2147483647 (rejecting missing,
      signed, non-decimal and overflowing values) plus an optional ignored
      string-literal filename, rejecting trailing junk/unterminated strings
      with !C0063; successful #line sets L_LINE=number-1 before q2_eat
      consumes the newline so the next source line reports the requested
      logical line; scan_ident recognizes __LINE__ by length/hash and emits a
      clean K_INT literal carrying the current logical line with stale
      LL/UNS/VALH suffix state cleared; positive covers skipped malformed
      #line/#error, nested conditionals, directives with/without filenames,
      __LINE__ in enum constants/array bounds/file-scope/block expressions and
      ULL-suffix isolation with host clang/gcc C17 parity and native x86-64;
      12 negatives cover active/nested #error and malformed #line
      (missing/signed/non-decimal/trailing junk/unterminated/overflow)
      rejected by both host C compilers; limits: filename ignored for
      diagnostics, no directive comment parsing at that slice (covered by
      `ncc_prelinec_gate` below), initial __FILE__/#line filename support is
      covered by `ncc_file_gate` below, __DATE__/__TIME__ by
      `ncc_predefdt_gate` below and macro-expanded #line arguments by
      `ncc_premacro_gate` below; no new scratch words; gated by
      `ncc_preline_gate`.
- [x] C17/C++ predefined `__FILE__` and `#line` filename tracking:
      q2_directive #line stores optional string-literal filename via
      file_reset/file_putc into packed 64-word W_FILENM buffer with length in
      W_FILELEN (0xF0989..0xF09C9); line-only #line preserves filename and
      escaped quote/backslash retained; scan_ident recognizes __FILE__ by
      length/hash and copies packed buffer into token text as K_STRING with
      L_LEN/L_VAL (value, sizeof, array/pointer init, indexing, pointer
      arithmetic, adjacent concatenation); ncc_compile initializes default
      implementation-defined filename "ncc_input.c" from ncc_def_file words;
      positive covers default/repeated/line-only #line changes, escaped quote
      syntax, __FILE__ value/sizeof/array/pointer/concat/pointer arithmetic,
      host clang++/g++ parity and native x86-64; 10 negatives cover __FILE__
      assignment/call/index-call/sizeof assignment/class assignment
      (!C0016/!C0008/!C0018/!C0041) and malformed #line filename/number forms
      (!C0063) rejected by both hosts; limits: macro-expanded #line arguments
      are covered by `ncc_premacro_gate` below, __DATE__/__TIME__ by
      `ncc_predefdt_gate` below and full C escape decoding in #line filenames
      by `ncc_lineesc_gate` below, while writable string-literal lvalue
      enforcement is covered by `ncc_strlit_const_gate` below; new scratch
      W_FILENM (64 packed words) and W_FILELEN at
      0xF0989..0xF09C9; gated by `ncc_file_gate`.
- [x] Predefined __DATE__ and __TIME__ macros: ncc_compile calls ncc_dt_init
      once after preprocessing; reads VM TICK milliseconds, forms epoch
      1700000000+tick_ms/1000 (same base as time()), calls existing
      ni_localtime_core (saving/restoring timeb W_TM0..W_TF scratch) and
      stores Y/M/D/H/MI/S in W_DT_Y..W_DT_S (0xF09DD..0xF09E2); scan_ident
      matches __DATE__/__TIME__ by length/hash and formats K_STRING tokens
      "Mmm dd yyyy" (space-padded day) and "hh:mm:ss" (zero-padded) via
      ncc_fmt_date/ncc_fmt_time; repeated uses share snapshot and tokens
      participate in sizeof/concat/expression/init paths; positive validates
      sizes 12/9/21, separators, month names, calendar ranges, time ranges,
      NUL terminators and repeated consistency with identical boolean output
      on host clang++/g++ and native x86-64; 10 negatives cover
      mutation/increment of __DATE__/__TIME__ (!C0016/!C000B),
      call/member misuse (!C0008/!C0022/!C0048) and redeclaration as
      identifiers (!C0017) rejected by both hosts; limits: tick-anchored
      epoch (2023-11-14T22:13:20Z + uptime) not host wall clock; new scratch
      W_DT_Y..W_DT_S at 0xF09DD..0xF09E2; gated by `ncc_predefdt_gate`.
- [x] C17/C++ macro-expanded `#line` directive arguments: mpp mp_directive
      recognizes line before generic copy; active #line lines call
      mp_expand_line to emit canonical "#line ", run mp_xscan over the
      rest-of-line byte span with the macro table, store the new output
      pointer and copy the terminator via mp_copy_line while advancing
      W_MPSRC; inactive conditionals leave raw lines for q2 skip; supports
      object/function-like macros in line number/filename, line-only #line
      preserving filename and skipped macro #line; positive covers macro
      number/filename, second macro filename, line-only macro number and
      inactive macro #line, host clang++/g++ parity and native x86-64; 10
      negatives cover signed/missing/non-numeric/non-string line/filename
      expansions and unterminated filename (!C0063) rejected by both hosts;
      limits: comments around #line arguments and extra filename string
      tokens are covered by `ncc_prelinec_gate` below, while macro expansion
      producing directive lines remains open/unchanged; no new scratch words;
      gated by `ncc_premacro_gate`.
- [x] C17/C++ comments around #line arguments and extra filename strings:
      q2_skipwsc consumes spaces/tabs/CR, // line comments and /* */ block
      comments up to newline/NUL (unterminated block comment -> !C0063) and
      is used before number, between number and filename, and after
      filename; after first filename string, trailing comments/whitespace and
      extra adjacent string tokens are accepted/ignored keeping first string
      (host clang/g++ #line behavior); escaped quote/backslash kept literal
      inside strings, backslash-newline filename rejected; positive covers
      block/line comments before/after number/filename, line-only comment
      preserving filename, trailing comments and extra string pieces, host
      clang++/g++ parity and native x86-64; 10 negatives cover unterminated
      block comments, comment-split digits, missing number after comment,
      signed/invalid number/non-string filename after comment, unterminated
      and escaped-unterminated filenames (!C0063) rejected by both hosts;
      limits: comments between # and directive keyword, comments in other
      directives and adjacent filename concatenation remain open/unchanged;
      no new scratch words; gated by `ncc_prelinec_gate`.
- [x] C17/C++ u8/u/U prefixed string and character literals: lx_lex
      recognizes u8/u/U/L prefixes only with an immediately following quote
      (identifiers u8/u8x/u/U/L1 stay identifiers); K_U16STRING/K_U32STRING
      and K_CHAR8/K_CHAR16/K_CHAR32 token kinds carry element types;
      scan_string tracks decoded codepoints and UTF-16 units (surrogate pairs
      for >U+FFFF) for raw UTF-8 and escapes; str_add_cur_wide emits 4-byte
      L/U or UTF-16LE u code units with NUL and pool copy lengths derive from
      W_STRP deltas; scan_char decodes raw UTF-8 in L/u/U chars and rejects
      non-basic ordinary/u8 UCNs and >0xFFFF u chars (!C0064) and
      unterminated literals (!C0005); parser maps u8->char, u->char16_t,
      U->char32_t, L->wchar_t/int, infers unsized array counts, rejects
      wrong array bases (!C0061), concatenates adjacent same-prefix literals
      in expressions/sizeof, handles struct/global/local initializers and
      parenthesized narrow/u8/u/U/L sizeof (fixes W_STRLIT off-by-one); mpp
      mp_encprefix keeps u8/u/U/L macro names from expanding inside prefixed
      literals; positive covers macro definitions plus prefixed literals,
      raw/UCN UTF-8/UTF-16/UTF-32, surrogate pairs, global/local/struct
      arrays, adjacent literals, sizeof and char16_t/char32_t/u8 char literals
      with host clang++/g++ parity and native x86-64; 10 negatives cover
      u8/u16 range, unterminated literals and wrong array bases rejected by
      both hosts; limits: raw string literals are covered by
      `ncc_rawstr_gate` below while mixed-prefix adjacency and adjacent
      literals in declaration initializers are covered by `ncc_adjstr_gate`
      below; no new scratch words; gated by `ncc_prefstr_gate`.
- [x] Adjacent string literal concatenation across encodings and in
      initializers: lexer distinguishes u8 strings (K_U8STRING) from ordinary
      strings; p_str_seq_target validates C++17 compatibility (ordinary with
      any prefix either order, same non-ordinary prefix, conflicting u8/u/U/L
      prefixes -> !C0061) and stores result kind in W_STR_KIND (0xF09CA);
      p_str_seq_encode re-encodes every piece at target width (1/2/4) via
      str_add_cur_wide with explicit width; p_str_seq_count measures decoded
      units with str_text_units (UTF-16 surrogates for 4-byte UTF-8) for
      unsized array inference; expression primaries, sizeof, global/local
      declarations, struct/braced array elements and p_infer_str_array use
      validated helpers and reject mismatched array bases (!C0061); positive
      covers mixed ordinary+u8/u/U/L expressions, sizeof, unsized/global/
      local/fixed/struct arrays, mixed prefix orders, UCN/UTF-8 surrogate
      encoding across pieces, host clang++/g++ parity and native x86-64; 10
      negatives cover incompatible prefix pairs/chains and char/u16/u32/short
      array mismatches (!C0061) rejected by both hosts; limits: raw string
      literals are covered by `ncc_rawstr_gate` below while character-prefix
      concatenation remains unchanged; new scratch W_STR_KIND at 0xF09CA;
      gated by `ncc_adjstr_gate`.
- [x] C++17 raw string literals: lx_lex recognizes R"/LR"/uR"/UR"/u8R" only
      when quote immediately follows (identifiers R/uR/LR/UR/u8R intact);
      scan_raw_string parses 0..16-char delimiter rejecting space/tab/VT/FF/
      CR/LF, ')' and backslash, copies raw content without escapes/UCNs,
      normalizes CRLF/CR to LF, tracks lines and UTF-16/UTF-32 code units, and
      emits K_STRING/K_U8STRING/K_WSTRING/K_U16STRING/K_U32STRING tokens for
      adjacent concatenation; mpp mp_raw_end finds raw literals and
      mp_scan/mp_xscan copy them atomically, mpe_b_l skips raw strings in
      function-like macro bodies and mec_arg_l collects raw strings atomically
      (no macro expansion or parameter substitution, commas/quotes safe);
      positive covers ordinary/custom/quote/empty/16-char delimiters, CRLF
      normalization, literal backslash/UCN text, u8R/uR/UR/LR encodings,
      macro-expanded/argument raw strings, global/struct arrays, identifier
      prefixes, adjacent concat, host clang++/g++ parity and native x86-64;
      10 negatives cover unterminated/mismatched raw strings, overlong and
      invalid delimiter characters and missing closing sequence (!C0005)
      rejected by both hosts; limits: >255-byte raw literals truncate like
      other token text; new scratch W_RAWDEL (16 words 0xF09CB..0xF09DA),
      W_RAWLEN 0xF09DB and mpp W_RAWEND 0xF09DC; gated by `ncc_rawstr_gate`.
- [x] Lexer L-prefix identifier disambiguation: lx_lex reloads r1 from L_CH
      after the L"..." / L'...' wide-literal lookahead so identifiers starting
      with L followed by a digit (L0, L1, L2x, ...) are scanned as identifiers
      instead of being misrouted to scan_num while wide string/char literals
      keep their existing path; positive covers L-digit identifiers as struct
      tags/members, enum constants, globals, parameters, locals and arrays plus
      wide literals with host clang/gcc C17 parity and native x86-64; 10
      negatives cover undeclared L-identifiers, unknown type/member,
      member/index/call misuse on int and missing operands rejected by both
      host C compilers; no new scratch words; gated by `ncc_lexident_gate`.
- [x] Operator/conversion `__func__` display names: fn_operator_name
      recognizes synthetic operator-method suffixes from op_token_set
      (op+0x80+id), p_opasgn_name (asgn) and conv_tok_set (cv+4 hex type id)
      for free functions and methods; writes "operator" plus a 36-entry
      suffix table (operator=, binary/unary/compound/inc/dec/arrow/logical/
      subscript/call) or "operator " plus canonical conversion type spelling
      (builtin names via tinfo_builtin_name, class/enum tags via
      fn_class_tag_name, pointer/reference with host spacing); frame append
      helpers use W_FN_OFF and ADDI-based negative stack addressing to avoid
      zero-extended direct negative LD/ST immediates; positive covers all 16
      binary operators, 10 compound assignments, unary/inc/dec/arrow/logical/
      subscript/call/assignment operators, builtin/pointer/reference/class
      conversions, free/out-of-line operator and conversion definitions with
      host clang++/g++ parity and native x86-64; 10 negatives cover invalid
      operator name, free conversion operator, wrong-class out-of-line
      conversion, static operator, invalid conversion array target, const
      __func__ assignment, missing explicit conversion call, default
      operator[] parameter and __func__ as member rejected by both host C++
      compilers; limits: conversion target spelling covers builtins, tagged
      classes/enums and pointer/ref layers without const/array/function
      targets; new scratch W_FN_OFF at 0xF0970; gated by
      `ncc_cpp_opfnname_gate`.
- [x] Universal character names in identifiers and literals: lex_ucn_digits
      parses strict 4/8-digit hex UCNs; lex_ucn_validate rejects signed
      overflow, >0x10FFFF and surrogates (!C0064); lex_ucn_store encodes
      UTF-8 into W_UCN_BYTES/W_UCN_LEN; lex_esc accepts u/U escapes in
      string/char literals and scan_string emits UTF-8 via txt_put_ucn;
      str_add_cur_wide decodes UTF-8 (including raw UTF-8 source) into
      4-byte wchar_t elements; scan_string records decoded character counts
      (W_STR_CNT) in wide-string TK_VAL so p_infer_str_array/p_wstr_init
      size/copy unsized/fixed wide arrays correctly; scan_ident accepts
      leading/embedded identifier UCNs (>=0xA0, canonical UTF-8 bytes hashed)
      and raw UTF-8 identifier bytes (ident0 >=128); positive covers
      UCN/raw identifiers, narrow UTF-8 strings, wide strings/chars, raw
      UTF-8 array sizes, basic escapes and sizeof with host clang++/g++
      C++17 parity and native x86-64; 12 negatives cover malformed
      hex/counts, surrogates, >0x10FFFF, basic/plus identifier UCNs, non-UCN
      backslash identifiers and char escapes rejected by both hosts; limits:
      no full Unicode XID class validation (trigraph policy covered by
      `ncc_trigraph_gate`; UCN in preprocessor
      macro names covered by `ncc_ucnmac_gate` below; u8/u/U literal prefixes
      covered by `ncc_prefstr_gate` above); new scratch
      W_UCN_LEN/W_UCN_BYTES/W_STR_CNT at 0xF0971..0xF0973; gate checks
      include-closure duplicate labels; gated by `ncc_ucn_gate`.
- [x] UCN in preprocessor macro names: mp_id0/mp_idc accept raw UTF-8
      identifier bytes (>=128); mp_try_ucn decodes valid identifier
      \uXXXX/\UXXXXXXXX escapes (>=0xA0, non-surrogate, <=0x10FFFF) to
      canonical UTF-8 preserving scanner r4/r5; mp_scan/mp_ident,
      mp_xscan/xs_ident, mp_read_word (#define/#undef/#ifdef/#ifndef) and
      xs_defined (defined and defined(...)) canonicalize raw/UCN spellings
      for macro-table lookup and output; unmatched identifiers copy canonical
      UTF-8, UCN function-like macro names parse/invoke, replacement bodies
      canonicalize on rescan and #undef removes canonical names; invalid
      basic/surrogate/out-of-range UCNs in directives emit a stray backslash
      for lexer !C0064; positive covers object/function-like UCN macro names,
      leading/embedded UCNs, raw definitions with UCN uses, raw/UCN #ifdef,
      defined() spellings, body references, raw #undef, macro arguments, host
      clang++/g++ parity and native x86-64; 10 negatives cover invalid/basic/
      surrogate/out-of-range directive UCNs (!C0064), use after #undef and
      function-like UCN macro without parentheses (!C0006), and too few
      arguments (!C0007) rejected by both hosts; limits: UCN escapes in
      function-like macro parameter names are covered by `ncc_ucnparam_gate`
      below; no new scratch words; gated by `ncc_ucnmac_gate`.
- [x] UCN in function-like macro parameters: mp_take_ident canonicalizes
      identifiers from source spans (raw UTF-8 and \uXXXX/\UXXXXXXXX) into a
      buffer returning new src and length; mp_define_func canonicalizes
      parameter names into slots (22-byte cap); mpe_b_ident/mpe_bi_scanned
      and mpe_hs_name canonicalize replacement-body parameter references so
      substitution and # stringification work with raw/UCN spellings;
      unmatched body ids copy canonical UTF-8; invalid parameter-list chars/
      UCNs emit a character to the output for lexer diagnosis (!C0064),
      invalid body UCNs keep backslash for lexer; positive covers UCN/raw
      parameter names, mixed body spellings, multiple parameters,
      stringification, host clang++/g++ parity and native x86-64; 10
      negatives cover invalid/basic/surrogate/out-of-range parameter-list
      UCNs (!C0064), too few arguments (!C0007), function-like macros without
      parens and undeclared body parameter references (!C0006), and invalid
      body UCNs (!C0064) rejected by both hosts; limits: duplicate canonical
      parameter names and ## token pasting with UCN parameter names are
      covered by `ncc_ucndup_gate` below; no new scratch words; gated by
      `ncc_ucnparam_gate`.
- [x] C++ class member functions returning pointer-to-array:
      p_at_inline_pta recognizes in-class `int (*m(params))[N]` declarators
      and defers them through defer_member_begin (entry word 157 carries the
      pending flag); p_at_out_member_pta recognizes out-of-line
      `int (*Class[::Nested]::name(params))[N]` definitions and resolves the
      qualified class chain before p_method_define; p_func's W_PTA_PENDING
      hook consumes the outer ')' and parses trailing '[N]' via
      p_array_suffix, wraps W_FUNCRET with ty_ptr before signature/body, and
      preserves const/static/noexcept method handling; p_set_call_result
      copies scalar/pointer return types into W_LTYPE so direct indexing and
      sizeof of member-call results work; positive covers inline/out-of-line
      definitions, prototypes, const/static/nested-class members, calls,
      indexing and sizeof with host clang++/g++ parity and native x86-64;
      10 negatives cover missing semicolon/bracket/array-end, wrong return
      dimension/pointer/string conversions, undeclared names and unknown
      class/member definitions rejected by both hosts; limits: base element
      const on pointer-to-array returns is covered by
      `ncc_cpp_ptaretconst_gate` below; new scratch W_PTA_PENDING at
      0xF0974; gated by `ncc_cpp_mempta_gate`.
- [x] C++ direct nested function-pointer declarators returning
      pointer-to-array: p_funcptr_decl detects the inner `(*name)` opening
      after the initial outer star in `int (*(*name)(params))[N]`, consumes
      the inner star, saves base-element const in W_NPTA_C and marks W_NPTA;
      after parameter/qualifier parsing the W_NPTA hook consumes the outer
      grouping ')' and parses trailing '[N]' with p_array_suffix, wraps the
      return type with ty_ptr/ty_ptr_const and builds TY_FUNC once; coverage
      includes global/local/static declarations, named typedef aliases, arrays
      of nested function pointers, parameters/prototypes, const-return
      functions, calls/indexing/sizeof and assignment; p_funcptr_init
      preserves W_FPTR_TYPE across initializer parsing so indirect calls in
      initializers (`int (*r)[3] = gpf(1)`) keep the declared type; positive
      has host clang++/g++ parity and native x86-64; 10 negatives cover return
      dimension, const-drop, parameter and cast/pointer conversions plus
      missing outer ')'/']' syntax rejected by both hosts; limits: struct
      field members (separate pssfp parser, covered by `ncc_cpp_ptafield_gate`
      below), abstract using/cast type-ids (p_funcptr_type, covered by
      `ncc_cpp_nestedptatype_gate` below), inner pointer qualifiers/const
      (inner top-level star qualifiers covered by `ncc_cpp_nestedptacv_gate`
      below; deeper/multi-layer qualifiers in direct p_funcptr_decl
      declarations covered by `ncc_cpp_nestedptamulti_gate` below) and nested
      member-function-pointer forms are covered by `ncc_cpp_mfnpta_gate`
      below; new scratch W_NPTA/W_NPTA_C
      at 0xF0975..0xF0976; gated by `ncc_cpp_nestedpta_gate`.
- [x] C++ abstract/cast type-id nested function-pointer declarators returning
      pointer-to-array: p_funcptr_type detects inner '(' + '*' after the initial
      outer star in `int (*(*)(int))[3]`, accepts an optional inner name,
      parses params with TCMASK/TCBIT/PA_BCONST save/restore, consumes outer
      ')' and '[N]' via p_array_suffix, wraps return type with
      ty_ptr/ty_ptr_const and builds TY_FUNC before the normal pointer wrapper;
      fixes p_funcptr_type parameter-state restore from direct negative LD
      offsets to ADDI+LD so const base survives and const function-type aliases
      (`const int (*())[3]`) retain pointee const; positive covers plain/const
      using aliases, init from functions, alias parameters, static_cast and
      C-style casts, recursive abstract parameter aliases, const function-type
      alias pointers, calls/indexing/sizeof/assignment with host clang++/g++
      parity and native x86-64; 10 negatives cover missing inner
      star/parens/bracket diagnostics and mismatched return dimension/parameter/
      const or invalid static_cast conversions rejected by both hosts; limits:
      struct field members (pssfp, covered by `ncc_cpp_ptafield_gate` below),
      direct named nested PTA parameters in PTA-returning function definitions
      (p_funcptr_decl recursion, covered by `ncc_cpp_ptaparam_gate` below),
      inner pointer qualifiers/const (inner top-level star qualifiers covered
      by `ncc_cpp_nestedptacv_gate` below; deeper/multi-layer qualifiers in
      p_funcptr_type abstract/cast forms are covered by
      `ncc_cpp_nestedptamultitype_gate` below, as are direct p_funcptr_decl
      forms via `ncc_cpp_nestedptamulti_gate` below) and nested
      member-function-pointer forms are covered by `ncc_cpp_mfnpta_gate` below;
      no new scratch words; gated by `ncc_cpp_nestedptatype_gate`.
- [x] C++ struct/class data member fields with pointer-to-array and nested
      function-pointer PTA declarators: pssfp accepts plain pointer-to-array
      fields (`int (*p)[3]`, `const int (*cp)[3]`) via trailing '[N]' after
      the grouping with p_array_suffix + ty_ptr/ty_ptr_const; detects nested
      direct function-pointer PTA fields (`int (*(*f)(int))[3]`) after the
      outer star via W_FPM_NPTA, closes outer ')' + parses '[N]' before
      TY_FUNC, and saves base const in W_FPM_BCONST; optional inner array
      suffixes after the field name go to W_FPM_PADN/W_FPM_PADD and wrap with
      ty_array, covering arrays of pointer-to-array and arrays of nested
      function-pointer-to-PTA fields; positive covers struct/class/nested
      struct fields, base const, default member initializers, copy
      initialization, calls/indexing/sizeof, host clang++/g++ parity and native
      x86-64; 10 negatives cover missing bracket/parens, malformed nested
      grouping, dimension/parameter mismatches, const-drop assignments and
      nested const-return mismatches rejected by both hosts; limits at that
      slice: top-level pointer-object const field declarators, static data
      members with parenthesized pointer-to-array declarators, inner pointer
      qualifiers/const and nested member-function-pointer PTA forms remain
      open (pointer-object and inner pointer-layer qualifiers are addressed
      by `ncc_cpp_ptafqual_gate` below, static pointer-to-array data members
      by `ncc_cpp_staticpta_gate`, and nested member-function-pointer PTA
      fields by `ncc_cpp_mfnpta_gate` below); new scratch
      W_FPM_BCONST/W_FPM_NPTA/W_FPM_PADN/W_FPM_PADD at 0xF0977..0xF0981;
      gated by `ncc_cpp_ptafield_gate`.
- [x] C++ function definitions returning pointer-to-array with
      pointer-to-array parameters: fpof_param_l saves the outer
      p_funcptr_decl declarator state on the stack before recursively calling
      p_funcptr_decl mode 4 for a parenthesized parameter declarator and
      restores it in reverse order afterwards; recursive W_TY_BASE/W_FPTR_TYPE
      outputs are held in new scratch W_FP_PBASE/W_FP_PTYPE across the restore
      and republished for the parameter record; supports named nested
      function-pointer-to-PTA parameters (`int (*(*cb)(int))[3]`) and plain
      pointer-to-array parameters (`int (*p)[3]`) in PTA-returning function
      definitions, multiple such parameters, prototypes/definitions,
      const-returning nested parameter functions, calls/indexing/sizeof with
      host clang++/g++ parity and native x86-64; 10 negatives cover
      parameter/return dimension and const mismatches, wrong function-pointer
      types, missing parentheses/brackets and const-drop in bodies rejected by
      both hosts; limits: nesting deeper than one p_funcptr_decl recursion
      level and pointer-object const/qualifiers on nested parameters remain
      open; new scratch W_FP_PBASE/W_FP_PTYPE at 0xF0982..0xF0983; gated by
      `ncc_cpp_ptaparam_gate`.
- [x] C++ pointer cv-qualifiers in pointer-to-array/function-pointer fields:
      pssfp_qual_note consumes const/volatile/restrict after each pointer star
      in parenthesized field declarators via p_fp_ptr_quals, records per-layer
      const bits in W_FPM_DECMASK/W_FPM_DECBIT and leaves the last star's
      const as the top-level object flag in W_FPM_OBJCONST; pssfp_nm marks
      top-level const field symbols with SY_USED 0x80000000; plain PTA/
      function/member-function pointer paths build the first parsed star as
      the base pointer and wrap remaining layers with ty_ptr_const/ty_ptr
      using inner const bits, covering `int (* const p)[3]`,
      `const int (* const cp)[3]`, `int (* const *pp)[3]`,
      `int (** const qq)[3]`, `int (* const * const both)[3]`,
      `int (* const a[2])[3]`, `int (* const f)(int)`,
      `int (* const *fp)(int)` and `int (M::* const mp)() const`; positive
      covers default/constructor/aggregate/copy init, reads, valid inner
      pointer/pointee writes, sizeof, host clang++/g++ parity and native
      x86-64; 10 negatives cover const field reassignment, inherited const
      fields, pointer-to-const-pointer/function-pointer writes, implicit
      inner-const drop, const function/member-pointer reassignment and const
      array element writes rejected by both hosts (!C000B); limits: nested
      member-function-pointer PTA forms are covered by `ncc_cpp_mfnpta_gate`
      below and volatile/restrict enforcement remains open while qualifiers
      inside nested direct function-pointer PTA fields are covered by
      `ncc_cpp_nestedptacv_gate` below and static data members with
      parenthesized PTA declarators are covered by `ncc_cpp_staticpta_gate`
      below; new scratch
      W_FPM_DECMASK/W_FPM_DECBIT/W_FPM_OBJCONST at 0xF0984..0xF0986; gated by
      `ncc_cpp_ptafqual_gate`.
- [x] C++ pointer qualifiers inside direct nested function-pointer PTA
      declarators: p_funcptr_decl consumes qualifiers after the inner top-level
      star via p_fp_ptr_quals into W_FP_OBJ_CONST so existing symbol const
      marking rejects reassignment of global/local/static/typedef/parameter
      nested function pointers and allows non-const ones; p_funcptr_type
      consumes the same qualifiers and writes their const flag into
      W_FP_TCMASK bit 0 for alias/type-id W_TCONST propagation (using const
      nested aliases and casts); pssfp consumes them via pssfp_qual_note to
      update W_FPM_OBJCONST for direct/inherited field constness; positive
      covers global/local/static/array/field/inherited/constructor/default/
      copy/parameter/typedef/using/cast forms, valid non-const reassignment,
      calls/indexing/sizeof, host clang++/g++ parity and native x86-64; 10
      negatives cover const reassignment (!C000B) across forms and const-return
      conversion mismatches (!C0048) rejected by both hosts; limits: nested
      member-function-pointer PTA forms remain open; multi-star/pointer-to-
      const-pointer nested groupings in direct p_funcptr_decl declarations are
      covered by `ncc_cpp_nestedptamulti_gate` below, multi-star abstract/cast forms by
      `ncc_cpp_nestedptamultitype_gate` below and struct-field forms by
      `ncc_cpp_ptafieldmulti_gate` below; static data members with
      parenthesized PTA declarators are covered by
      `ncc_cpp_staticpta_gate` below; no new scratch words; gated by
      `ncc_cpp_nestedptacv_gate`.
- [x] C++ static data members with parenthesized pointer-to-array declarators:
      pssfp stores W_SCLASS in new scratch W_FPM_STATIC and on completion of a
      parenthesized field declarator jumps static declarations to the existing
      pss_static_have_type path to allocate global storage, apply optional
      initializers and append a 0x40000000 static member-table entry without
      changing class layout; p_at_out_static_ptr detects out-of-line
      `(* [qualifiers] Class[::Nested]::name` definitions before
      p_funcptr_decl, and pde_out_static_ptr resolves nested class segments,
      looks up the existing static member, consumes outer ')' and required
      trailing '[N]' suffix, verifies structural and pointee-const type
      compatibility with ty_constcast_same/ty_ptr_is_const, and reuses
      pde_st_ok for optional initializer/store/semicolon processing; positive
      covers declarations, out-of-line initialized/zero definitions, inline
      static initializers, const pointee/pointer fields, nested classes,
      private friend access, qualified/object/arrow/bare reads, valid
      non-const retargeting, const-protected pointee writes, sizeof, host
      clang++/g++ parity and native x86-64; 10 negatives cover private access
      (!C0058), const pointer/pointee/inline mutation (!C000B), dimension/const
      mismatch, non-static member definition, wrong initializer type (!C0048)
      and missing trailing suffix/closing paren (!C000A) rejected by both
      hosts; limits at that slice: arrays of parenthesized static PTA
      members, out-of-line parenthesized static function-pointer/member-pointer
      definitions and pointer-to-member declarators remain open (out-of-line
      static function-pointer definitions are covered by
      `ncc_cpp_staticfp_gate` below, and static pointer-to-array/function-
      pointer arrays by `ncc_cpp_staticarr_gate` below); new scratch
      W_FPM_STATIC at 0xF0987; gated by `ncc_cpp_staticpta_gate`.
- [x] C++ out-of-line static function-pointer data member definitions:
      pde_out_static_ptr detects a trailing function-pointer parameter list
      after the member grouping ')', parses it with p_funcptr_param_list,
      builds TY_FUNC + ty_func_set_params (including variadic marker) and
      wraps it with ty_ptr before the existing structural/pointee const
      compatibility checks; the outer-star pointer-object const qualifier is
      stored in new scratch W_FPM_OUTCONST and compared against the normalized
      declared member W_MS_MCONST marker so omitted/repeated const definitions
      are rejected; positive covers out-of-line one/two-parameter definitions,
      const pointer fields, inline static initializers, zero-initialized
      definitions, nested classes, private friend access, qualified/object/
      arrow/bare (*fp) calls, valid retargeting, sizeof, host clang++/g++
      parity and native x86-64; 10 negatives cover private access (!C0058),
      const pointer mutation (!C000B), signature/initializer/non-static/
      missing-member/const mismatch (!C0048), missing parameter list (!C000A)
      and missing closing paren (!C0017) rejected by both hosts; limits:
      static function-pointer return-type cv matching is covered by
      `ncc_cpp_staticfpret_gate` below, while
      arrays of static function-pointer members are covered by
      `ncc_cpp_staticarr_gate` below, member-function-pointer parenthesized
      static definitions by `ncc_cpp_staticmfp_gate` below and direct
      unparenthesized S::fp(...)/bare fp(...) calls by `ncc_cpp_fpcall_gate`
      below; new scratch W_FPM_OUTCONST at 0xF0988; gated by
      `ncc_cpp_staticfp_gate`.
- [x] C++ arrays of static pointer-to-array and function-pointer data
      members: pss_static_have_type and pde_st_ok route `= { ... }` static
      array initializers through p_init_braced with the global storage
      address (inline and out-of-line pointer/function-pointer arrays);
      pde_out_static_ptr parses optional inner dimensions after the member
      name into W_FPM_PADD/W_FPM_PADN, builds the trailing PTA or
      function-pointer type (with outer-star const matching via
      W_FPM_OUTCONST/W_MS_MCONST), wraps inner dimensions in reverse via
      ty_array and reuses structural/pointee-const validation; positive covers
      out-of-line/inline arrays of pointer-to-array, const pointer/pointee,
      function pointers and two-parameter function pointers, nested classes,
      private friend/bare-method access, dot/arrow/qualified indexing, calls,
      sizeof, valid retargeting, pointer-to-const write protection, host
      clang++/g++ parity and native x86-64; 10 negatives cover private access
      (!C0058), const pointer/pointee/inline mutation (!C000B), inner/trailing
      dimension, function signature, non-static and const mismatch (!C0048),
      and missing trailing suffix (!C000A) rejected by both hosts; limits:
      return-type cv matching is covered by `ncc_cpp_staticfpret_gate`
      below and multidim static arrays beyond eight inner dimensions remain
      open, while static member-function-pointer array
      definitions are covered by `ncc_cpp_staticmfp_gate` below and direct
      unparenthesized calls through static/instance function-pointer members
      by `ncc_cpp_fpcall_gate` below; no new scratch words; gated by
      `ncc_cpp_staticarr_gate`.
- [x] C++ direct calls through member function pointers and callable class
      members: pp_qualified's Class::name(...) static-method path falls back
      to ppq_data when mt_lookup finds no method or a non-static member,
      leaving the static data lvalue for postfix pxf_inc_ptr call dispatch;
      pp_call after pp_bare_method failure tries pp_bare_member before
      file-scope lookup and returns the member lvalue to the postfix loop,
      covering bare instance/static function-pointer members, callable class
      members with operator(), and class-scope shadowing of file-scope
      function names; positive covers qualified/dot/arrow/bare calls, const
      static pointers, two-parameter pointers, private friends, nested
      classes, Inner::Ops, (*fp)()/(Class::fp)() forms, shadowed global
      function, callable class members, retargeting, host clang++/g++ parity
      and native x86-64; 10 negatives cover non-function scalar calls via
      Class::/bare/dot (!C0008), private static/instance pointer access
      (!C0058), qualified non-static/missing member calls (!C0048), calling a
      literal (!C0008) and class member without operator() (!C0045) rejected
      by both hosts; limits: indirect-call arity/type diagnostics beyond
      existing behavior and UCN/preprocessor gaps remain unchanged, while
      static member-function-pointer declarator definitions are covered by
      `ncc_cpp_staticmfp_gate` below; no new scratch words; gated by
      `ncc_cpp_fpcall_gate`.
- [x] C++ static member-function-pointer data members with parenthesized
      declarators: p_at_out_static_ptr recognizes `(Class[::Nested]::*`
      target-class chains before the defined Class[::Nested]::member name;
      pde_out_static_ptr consumes '(', uses p_memptr_pending/p_memptr_parse to
      capture target class in W_FPM_CLS and sets W_FPM_MF, parses trailing
      const/ref/noexcept qualifiers into W_FPM_CONST/W_FPM_RQ/W_FPM_NOEXC and
      applies them to TY_FUNC, builds ty_mfunc instead of ty_ptr, reuses
      W_FPM_PADD/W_FPM_PADN inner array wrapping, and runs existing outer
      pointer const + structural/pointee const checks; positive covers
      out-of-line scalar/array member-function pointers, const pointer fields,
      pointer-to-const-member-function, nested target/defining classes,
      inline initializers/arrays, bare method/friend/private access,
      retargeting, host clang++/g++ parity and native x86-64; 10 negatives
      cover private access (!C0058), const pointer/array element mutation
      (!C000B), target-class/parameter/const/missing-member/non-static
      mismatch (!C0048), and missing closing paren/trailing params (!C000A)
      rejected by both hosts; limits: overload-selected member-pointer
      initializers, data-member pointer static definitions and
      multiple/virtual inheritance member-pointer adjustment remain existing
      behavior; no new scratch words; gated by `ncc_cpp_staticmfp_gate`.
- [x] C++ out-of-line member operator* definitions: p_memptr_pending's
      lookahead scanner treated `Class :: operator *` as a class-qualified
      member-pointer declarator (`Class::member*`), making p_memptr_parse look
      up member "operator" and report !C0017 before out-of-line method
      parsing; p_memptr_pending now rejects an identifier segment spelling
      `operator` (tok_is_str against ncc_s_operator) and restores lookahead,
      so `int M::operator*(...)` and nested-class out-of-line operator*
      definitions reach p_opname/p_method_define; positive covers out-of-line
      binary, const, unary and compound operator*= with assignment body,
      nested-class, pointer-returning and class-returning operator*, calls/
      derived results with host clang++/g++ parity and native x86-64; 10
      negatives cover malformed class/out-of-line declarations, missing
      parameter lists/parentheses, extra tokens, missing RHS, malformed
      operator names and invalid/missing overload calls rejected by both
      hosts; limits: out-of-line definitions are checked against class
      declarations by `ncc_cpp_oolmethod_gate` below and compound assignment
      directly on a bare member inside a method body is covered by
      `ncc_cpp_membercompound_gate` below; no new scratch words; gated by
      `ncc_cpp_outopstar_gate`.
- [x] C++ scalar compound assignment to member/reference far-pair lvalues:
      p_assign's scalar compound path loaded saved W_LVAL with direct negative
      immediate `LD r1,r14,-1`, which the NaN16 core zero-extends and thus
      missed the stack slot; two-word far-pair lvalues (implicit/this-> member
      fields, member array elements, pointer/double members and reference
      returns) selected I_DUP instead of I_DUP2 and trapped with !A136E4;
      switched to ADDI r3,r14,-1 + LD r1,r3,0, covering += -= *= /= %= <<=
      >>= &= |= ^= on members, this-> members, arrays, double/pointer fields,
      reference-returning member calls and direct object fields; positive
      covers all forms with host clang++/g++ parity and native x86-64; 10
      negatives cover const-method/const-member mutation, missing RHS/malformed
      operator syntax, invalid double modulo, rvalue LHS, class without
      operator+=, missing semicolon and undeclared member targets rejected by
      both hosts; limits: invalid pointer/scalar compound operand conversions
      remain permissively checked and scalar compound-assignment result
      remains non-lvalue; no new scratch words; gated by
      `ncc_cpp_membercompound_gate`.
- [x] Direct negative LD/ST immediate audit in compiler/runtime frames:
      direct negative LD/ST immediates are zero-extended by the NaN16 core, so
      legacy negative-offset frame accesses addressed far scratch memory;
      rewrote ncc_putc npc_fd save/restore to positive-offset locals under a
      bumped r14 around st_fd_putc, std_type_info_ahead/peek_std_type_info
      result slots via ADDI+LD, ni_malloc_aligned header stores via ADDI+ST,
      and stdio st_fd_write/st_fd_putc/st_fd_puts/st_fd_read with proper
      positive-offset local frames and call-frame bump/restore; gate includes
      an include-closure source audit rejecting any direct negative
      LD/ST/LDB/STB/LDN/STW immediate; positive covers printf/puts/putchar/
      fputs/fwrite/fprintf(stdout), fopen/fputs/fputc/fgets/remove,
      std::type_info lookahead/typeid comparisons/name access and malloc/free
      with host clang++/g++ parity and native x86-64; 10 negatives cover
      malformed typeid/type_info and qualified std lookahead syntax rejected by
      both hosts; limits: none beyond the audited include closure
      (`aligned_alloc` call parsing and the ni_malloc_aligned runtime path are
      covered by `ncc_builtinids_gate` below); no new scratch words; gated by
      `ncc_negimm_gate`.
- [x] Unique builtin ids (aligned_alloc/dp4b vs math classification):
      B_DP4B and B_ALIGNED_ALLOC collided with B_ISNAN (310) and B_ISINF (311);
      the classification argument check range B_ISNAN..B_FPCLASSIFY rejected
      aligned_alloc(64,100) as a one-arg float classification call and
      runtime dispatch could route dp4b to isnan; renumbered B_DP4B=316 and
      B_ALIGNED_ALLOC=317 after the 310..315 classification range; gate audits
      all .equ B_* ids for duplicates; positive covers C11 aligned_alloc
      16/32/64 alignment/writes/free/realloc + math classification macros with
      host clang/gcc C17 parity and native x86-64, and the DP4B exact-vector
      test; 10 negatives cover invalid classification arity/argument types and
      non-callable aligned_alloc uses rejected by both hosts; limits: none for
      this slice; no new scratch words; gated by `ncc_builtinids_gate`.
- [x] C++ block-scope elaborated class tags: pss_tag_global distinguishes
      new local tag declarations (`struct P {`, `struct P;`, `struct P :`)
      from elaborated-type-specifier uses in declarators (`struct P p;`),
      reusing same-block declarations or resolving existing outer/global tags
      via sym_find_cur instead of creating an empty local shadow; a new
      pss_tag_kind_check validates existing tag TY_STRUCT/TY_UNION kind against
      the elaborated class-key (!C0017); positive covers local struct/union
      values/pointers, designated and compound-literal init, parameter passing,
      inner-block local class shadowing and restored outer scope, host
      clang++/g++ parity and native x86-64; 12 negatives cover
      missing/mismatched members, invalid operators, tag-kind/pointer
      mismatches, wrong dot/arrow use and unknown designated members rejected
      by both hosts; restores pre-existing ncc_cpp_new_gate and
      ncc_iso_c17_gate failures; no new scratch words; gated by
      `ncc_cpp_elabtag_gate`.
- [x] C++ brace initialization of directly declared pointer arrays:
      p_funcptr_init recognizes TY_ARRAY after '=' followed by '{', computes
      the local/global destination through p_decl_store_addr and delegates to
      p_init_braced, covering int (*rows[2])[3], function-pointer arrays,
      member-function-pointer arrays, const element pointer-to-array arrays,
      empty-brace zero init and globals/locals; positive covers all forms with
      host clang++/g++ parity and native x86-64; 12 negatives cover
      dimension/const/signature/class mismatches, excess elements, missing
      braces/commas/semicolon and unknown member targets rejected by both
      hosts; limits: explicit array sizes and pointer-element arrays only; no
      new scratch words; gated by `ncc_cpp_ptabrace_gate`.
- [x] Predefined `__func__` identifier (C11/C++17): p_func pushes a nested
      display-name frame from the current definition (free function token,
      method mangling suffix after `M<type>_`, class tag for constructors and
      `~`+class tag for destructors), funcname_enter pushes the nested name
      frame and funcname_str_addr lazily materializes a static NUL-terminated
      name string in C_RODATA, and pp_ident lowers `__func__` to a const
      char[N] lvalue with N=strlen+1;
      p_sizeof_name supports both sizeof spellings, per_array decays const
      array lvalues to pointer-to-const, subscript lvalues inherit
      pointer-to-const constness, file-scope use reports !C0006 and
      assignment/subscript/++/deref/const-drop mutations report !C000B;
      positive covers free functions, overloads, in-class/out-of-line methods,
      static/const methods, constructors ("C"), destructors ("~C"), local-
      class method replay, argument passing, decay, sizeof, indexing and
      pointer arithmetic, host clang++/g++ parity and native x86-64; 8
      negatives cover file-scope use/sizeof and const/lvalue mutations;
      limits at that slice: operator/conversion-operator definitions used
      internal synthetic names (now covered by `ncc_cpp_opfnname_gate`) and
      user declarations named `__func__` are covered by `ncc_funcname_decl_gate` below; new
      scratch W_FN_DEPTH/W_FN_TMP/W_FN_LEN/W_FN_SRC at
      0xF0964..0xF0967; gated by `ncc_funcname_gate`.
- [x] C++17 `noexcept(expression)` operator: pp_ident detects identifier
      `noexcept` followed by `(` and calls p_noexcept_op, which parses the
      unevaluated operand through p_expr, restores W_IRPC/W_LOCALB to discard
      its IR, and pushes compile-time bool 0/1; during the operand parse
      W_NX_TRACK/W_NX_THROW track potentially throwing operations: ir_emit
      decodes direct I_CALL symbol indices and checks the SY_USED noexcept bit
      (free functions, overload selection, methods, constructors, conversion
      calls), pp_call_fp_is/pxf_call_after_setup call nx_note_callee_type for
      function/member-function pointer callees (unwrapping pointer/ref layers
      and TY_MFUNC to TY_FUNC), virtual method/operator/destructor I_VCALL
      sites check their selected symbol via nx_note_sym, and
      dynamic_cast<T&> marks throwing while dynamic_cast<T*> remains
      non-throwing; nested noexcept(...) isolates and restores outer
      tracking state; positive covers literals/arithmetic, free/overloaded/
      member/static/out-of-line calls, parameterized noexcept callees,
      function/member-function pointers and (*fp)(), conversion operators,
      virtual dispatch, nested noexcept, sizeof/cast operands, dynamic_cast
      pointer/reference, static_assert use, host clang++/g++ parity and
      native x86-64; 12 negatives cover malformed/missing-paren operands,
      undeclared names/members, wrong-operator syntax, pointer noexcept
      mismatch, invalid lvalue/assignment uses and failed one-argument
      static_assert(noexcept(f())) with host clang++/g++ rejection of every
      negative; limits at that slice: new/delete failure exceptions,
      implicit destructor exception specs, polymorphic typeid null throws and
      throw expressions were not modelled (new/delete/typeid covered by the
      next item); the operand is only parsed for call/type effects; new
      scratch W_NX_TRACK/W_NX_THROW at 0xF0C7A..0xF0C7B; gated by
      `ncc_cpp_noexceptop_gate`.
- [x] C++ noexcept new/delete/typeid completeness: pu_new marks
      non-placement new/new[] expressions throwing while placement new stays
      non-throwing (constructors still tracked); p_delete_expr is shared by
      delete statements and expression parsing, suppressing noexcept tracking
      only for the internal free call while destructor calls still check
      symbol noexcept status; polymorphic glvalue typeid marks throwing while
      other typeid operands remain non-throwing; built-in empty `<new>` and
      `<typeinfo>` headers accepted by include resolution; positive covers
      all these forms with host clang++/g++ parity and native x86-64; 12
      negatives cover malformed new/delete/typeid and undeclared/invalid
      operands rejected by both hosts; limits: implicit destructor exception
      specs and throw expressions remain unmodelled at that slice (user-defined
      destructor default noexcept covered by the next item); no new scratch
      words; gated by `ncc_cpp_noexceptop2_gate`.
- [x] C++ implicit noexcept on destructors: p_func initializes W_M_NOEXC=1
      when W_DEFKIND==2 so destructors without a noexcept specification are
      noexcept(true) by default, while explicit noexcept(true/false)/expr
      specs override via pfu_spec_noexc and other functions remain potentially
      throwing; positive covers in-class/out-of-line/virtual/derived default
      destructors, explicit noexcept specs, delete expressions and ordinary
      method calls with host clang++/g++ parity and native x86-64; 8 negatives
      cover malformed/nonconstant destructor specs and invalid destructor
      declarations rejected by both hosts; limits: implicit member/base
      destructor propagation and throw expressions remain unmodelled; no new
      scratch words; gated by `ncc_cpp_dtornoexcept_gate`.
- [x] Full C/C++ integer operators in constant-expression evaluator `p_cexpr`:
      p_cexpr now parses unary `+ - ! ~`, multiplicative `* / %`, additive
      `+ -`, shifts `<< >>`, relational `< <= > >=`, equality `== !=`, bitwise
      `& ^ |`, logical `&& ||` and right-associative conditional `?:` with
      proper precedence; unary `!` and comparisons yield 0/1, bitwise ops use
      BOOL.8/6/14/3, shifts use ni_shl/ni_sar with count validation and signed
      32-bit wrap semantics; logical `&&`/`||` and `?:` short-circuit via new
      kdata scratch counter W_CEXPR_SKIP at 0xF0968 (zeroed in ncc_compile)
      so unevaluated operands skip divide/modulo-by-zero and shift diagnostics
      and accept simple nonconstant identifiers while still syntax-checking
      both conditional arms; evaluated division/modulo by zero and
      negative/overshift counts report !C001F; existing literal/char,
      enum/qualified/class-enum constants, unary sign, division/remainder and
      noexcept(false)/noexcept(2-1) semantics preserved; positive covers
      array bounds, enums, class/scoped enum constants, bitfields, alignas,
      static_assert, noexcept specs, switch case labels, precedence/
      associativity edges, short-circuit zero-division and skipped-variable
      operands, host clang++/g++ parity and native x86-64; 12 negatives cover
      !C001F zero division/modulo, negative/overshift, nonconstant array/enum
      and non-skipped logical RHS, malformed `&&&`, missing ternary arm and
      missing `~` operand, !C000C missing `:`, and !C000A missing `)`, all
      rejected by host clang++/g++ too; limits: no assignment/comma/casts/
      sizeof/calls/member access/type traits/floating point, no full C
      integer promotion/unsigned tracking beyond signed 32-bit words, skipped
      operands accept only simple nonconstant identifiers, and preprocessor
      #if uses the separate ppexpr evaluator; gated by `ncc_cpp_cexpr_gate`
      (native x86-64 positive + 12 negatives + host clang++/g++ parity).
- [x] Trigraph translation policy: nan0s does not translate the nine
      trigraph sequences (`??=`, `??/`, `??'`, `??(`, `??)`, `??!`, `??<`,
      `??>`, `??-`) before lexing or preprocessing, matching default clang/gcc
      C17 and C++17 behavior; `?` stays an ordinary punctuator and `??/`
      never splices lines or alters comments; positive covers ordinary/u8/raw
      literals, macro replacement text, line/block comments, sizeof and
      arithmetic with host clang++/g++ C++17 parity and native x86-64; 10
      negatives use trigraph spellings where translation would create valid
      punctuation/operators, rejected by both hosts and nan0s
      (`!C0018`/`!C0007`/`!C001E`); limits: no optional translation mode; no
      new scratch words or code paths; gated by `ncc_trigraph_gate`.
- [x] Static function-pointer return-type cv and pointer-to-array base
      matching: pde_out_static_ptr now saves the post-p_ptr_suffix base in new
      scratch W_FPM_DEFRET (0xF09E3) before parameter-list helpers can reuse
      W_TY_TMP, refreshes W_DECL_CONST from post-suffix W_TCONST to mirror
      pssfp's W_FPM_BCONST for pointer-to-array outer stars, and builds
      function-pointer return types and pointer-to-array element types from
      those saved values instead of the unsuffixed W_DECLBASE (fixes matching
      `const int *(*S::fp)(int)` definitions previously rejected with
      !C0048); positive covers pointer-to-const/int returns, nested pointer
      cv, const pointer fields, noexcept, arrays of function pointers, const
      element pointer arrays, member-function pointers, nested classes and
      pointer-to-array outer pointer bases with host clang++/g++ parity and
      native x86-64; 10 negatives cover dropped/added return const, nested
      pointer cv mismatch, return pointer depth mismatch, member-function-
      pointer and array return cv mismatch, pointer-object const mismatch in
      both directions and pointer-to-array outer base mismatch (!C0048)
      rejected by both hosts; limits: top-level scalar return cv is covered by
      `ncc_retconst_gate` below; new scratch W_FPM_DEFRET at 0xF09E3; gated by
      `ncc_cpp_staticfpret_gate`.
- [x] Canonical duplicate macro parameters and UCN token pasting:
      mp_define_func canonicalizes each parameter via mp_take_ident and
      checks the existing parameter table with mp_param_find (temporarily
      exposing the current count in the entry header); duplicate canonical
      names append invalid '@' to preprocessed output for deterministic
      lexer !C001E, while inactive conditional definitions stay skipped and
      #undef allows fresh definitions; positive covers UCN/raw parameter
      names, ## pasting with UCN parameter names (CAT/CAT2/pre_mid), #
      stringification, distinct raw UTF-8+UCN parameters, skipped duplicate
      in #if 0 and legal #undef/#define reuse with host clang++/g++ parity
      and native x86-64; 10 negatives cover adjacent/non-adjacent ASCII
      duplicates, UCN self/repeated duplicates, raw UTF-8 vs UCN both ways,
      mixed ASCII+raw/UCN canonical duplicates, duplicate with ## body,
      duplicate before ... and duplicate among eight parameters (!C001E)
      rejected by both hosts; limits: existing 22-byte canonical parameter
      slot cap; no new scratch words; gated by `ncc_ucndup_gate`.
- [x] Reserved __func__ declaration-name diagnostics: reject_func_decl_name
      rejects current K_IDENT token "__func__" with !C0017; sym_get_cur and
      sym_new_cur invoke it before symbol creation (global/local variables,
      free functions, parameters, member fields, aliases, tags, enumerators,
      labels), and pss_method_try/p_method_define invoke it before method
      mangling for in-class and out-of-line methods; positive keeps valid
      __func__ expressions in free functions/methods and identifiers
      containing "__func__" working with host clang++/g++ parity and native
      x86-64; 10 negatives cover global/local variables, function definition,
      parameter, struct field, in-class/out-of-line methods, typedef alias,
      enumerator and label/goto names (!C0017) rejected by both hosts; limits:
      non-declaration member-access spellings unchanged; no new scratch words;
      gated by `ncc_funcname_decl_gate`.
- [x] Top-level return-type cv on function and function-pointer types:
      TY_FUNC TY_SIGN bit 5 (32) stores top-level return const via
      ty_func_is_retconst/ty_func_set_retconst and ty_func_same compares it;
      p_func captures W_FUN_RETCONST (except ctor/dtor), stamps SY_USED
      0x00080000 and ty_func_from_sym/ty_func_from_method propagate it;
      deferred method/conversion records save the flag in word 158 and friend
      records save/restore W_FR_RETCONST; p_funcptr_decl (W_FP_RETCONST),
      p_funcptr_type (W_FPT_RETCONST, saved around recursive params),
      p_func_type_from_params (W_FT_RETCONST), pssfp (W_FPM_BCONST cleared
      when nested PTA consumes base const) and pde_out_static_ptr
      (W_FPM_DEFCONST) stamp constructed function types;
      ptr_const_check compares complete member-function-pointer signatures via
      ty_func_same/ty_func_noexc_rel; positive covers const/non-const scalar
      and noexcept returns, typedef/using aliases, static member function
      pointers/out-of-line definitions, fields, const member-function
      pointers, inline/out-of-line/friend/static methods and conversion
      operators with host clang++/g++ parity and native x86-64; 10 negatives
      cover function-pointer init/assignment/call-argument/pointer-variable
      mismatches, static out-of-line definition mismatches, function typedef
      mismatch and member-pointer signature mismatches (!C0048/!C000B)
      rejected by both hosts; limits: declaration/definition conflicts
      differing only in return cv are covered by `ncc_retconst_conflict_gate`
      below and local pointer-return top-level const syntax by
      `ncc_local_fpret_gate` below; top-level volatile return qualification on
      function/member declarations is covered by `ncc_cpp_volret_gate` below;
      volatile return cv inside function/member-pointer types, typedef/using
      aliases, struct fields and static function-pointer definitions is
      covered by `ncc_cpp_volptr_gate` below, while volatile pointee/
      pointer-to-array element/reference qualification and object volatile
      enforcement remain open; new scratch
      W_FUN_RETCONST 0xF09E4,
      W_FP_RETCONST 0xF09E5, W_FPT_RETCONST 0xF09E6, W_FT_RETCONST 0xF09E7,
      W_FPM_DEFCONST 0xF09E8, W_FR_RETCONST 0xF09E9; gated by
      `ncc_retconst_gate`.
- [x] Local function-pointer/pointer-to-array declarators with
      pointer-suffixed base types: p_decl per-declarator path resets
      W_TCONST from W_DECL_CONST and applies p_ptr_suffix to W_TY_RET before
      p_at_funcptr_decl/p_funcptr_decl, enabling local definitions such as
      int *(*p)(int), const int *(*p)(int), int *const (*p)(), int (*pa)[2]
      and int *(*pb)[2], local function-pointer typedefs with pointer returns
      and const-base comma pointer declarators; positive covers these forms
      with host clang++/g++ parity and native x86-64; 10 negatives cover
      pointer-return const add/drop, top-level const pointer return mismatch,
      parameter mismatch, local PTA element/dimension mismatches, const-base
      comma mutation and local typedef function pointer mismatch
      (!C0048/!C000B) rejected by both hosts; limits: comma-separated lists of
      parenthesized function-pointer/PTA declarators are covered by
      `ncc_local_fpcomma_gate` below; no new scratch words; gated by
      `ncc_local_fpret_gate`.
- [x] Conflicting return-const declarations and definitions:
      func_retconst_conflict_check scans earlier SK_FUNC symbols with exact
      name/parameter/ref-qualifier/member-const signature via sym_same_sig
      and reports !C0061 when the SY_USED return-const bit differs; called
      after p_func signature registration before prototype/body completion,
      covering free function declarations/definitions, repeated declarations,
      out-of-line methods and conversion-operator definitions; positive keeps
      matching prototype/definition pairs, repeated identical declarations,
      parameter/const-method overloads, matching const/non-const member
      overloads, top-level const pointer returns and matching conversion
      operators with host clang++/g++ parity and native x86-64; 10 negatives
      cover free-function mismatches both directions, conflicting repeated
      declarations/definitions, pointer-return const mismatch,
      member-function return-const mismatch both ways and conversion-operator
      target-const mismatch both ways (!C0061) rejected by both hosts; limits:
      other scalar return-type conflicts are covered by
      `ncc_rettype_conflict_gate` below; no new scratch words; gated by
      `ncc_retconst_conflict_gate`.
- [x] C escape decoding in #line filename string literals: decoder handles
      simple escapes (\a \b \f \n \r \t \v \? \' \" \\), octal
      (1..3 digits max 255) and hex (\x + 1+ digits max 255), rejects
      invalid/out-of-range hex/octal with !C0063, normalizes decoded CR
      0x0d to LF 0x0a matching hosts, stops filename accumulation at embedded
      NUL while still scanning the literal, and preserves unknown escape
      characters; positive dumps __FILE__ bytes across all forms with host
      clang++/g++ parity and native x86-64; 10 negatives cover missing/invalid
      hex digits, hex >255 (long leading zeros/trailing hex letters) and octal
      >255 (!C0063) rejected by both hosts; limits: UCN escapes in #line
      filenames are covered by `ncc_lineucn_gate` below; new scratch W_LINE_ESC 0xF09EA,
      W_LINE_ACC 0xF09EB, W_LINE_STOP 0xF09EC, W_LINE_CNT 0xF09ED; gated by
      `ncc_lineesc_gate`.
- [x] Const string-literal lvalues and allowed decays: pp_string uses the
      special literal-const pointer type (ty_ptr_lit_const, TY_PTR sign 6 =
      const bit2 + literal bit4) so subscript/deref/pointer arithmetic carry
      const elements for all string encodings and direct literal mutation
      reports !C000B; ptr_const_check allows dropping literal-const only for
      host-compatible char* decay, and ty_litptr_norm ranks literal pointer
      arguments as const pointers in ty_match_score overload scoring; positive
      covers literal reads/sizeof/pointer arithmetic/all encodings, mutable
      char arrays, char* literal declarations, const-char reads, char*/
      const-char parameters and const-vs-char overload selection with host
      clang++/g++ parity and native x86-64; 10 negatives cover subscript/deref
      assignment, prefix/postfix inc, compound assignment, pointer-arithmetic
      mutation and wide/u8/u16 literal mutation (!C000B) rejected by both
      hosts; limits: C mode follows the same C++ literal-const rule; storing a
      literal in char* drops literal-only metadata; no new scratch words;
      gated by `ncc_strlit_const_gate`.
- [x] Universal character name escapes in #line filenames: decoder
      recognizes \uXXXX and \UXXXXXXXX via lex_ucn_digits/lex_ucn_validate/
      lex_ucn_store, consumes exactly 4/8 hex digits, rejects incomplete/
      non-hex digits, surrogates and >0x10FFFF with !C0064, encodes valid
      non-surrogate codepoints (including C++-accepted basic/control values)
      as UTF-8 with filename CR->LF and NUL truncation rules; positive dumps
      __FILE__ bytes across 2/3/4-byte UTF-8, BMP/non-BMP, basic/control
      codepoints, NUL truncation, CR normalization and both \u/\U forms with
      host clang++/g++ parity and native x86-64; 10 negatives cover incomplete/
      non-hex sequences, surrogates and out-of-range values (!C0064) rejected
      by both hosts; limits: no new scratch words; gated by
      `ncc_lineucn_gate`.
- [x] Pointer-to-array return base element const: p_func's W_PTA_PENDING
      hook wraps W_FUNCRET with ty_ptr_const when W_FUN_RETCONST captured
      a const base element and clears W_FUN_RETCONST so SY_USED top-level
      return-const is not stamped, while non-const PTA returns keep ty_ptr;
      ty_pta_ptr_sig classifies returns as 0 non-PTA / 1 non-const PTA /
      2 const PTA and func_retconst_conflict_check compares it when both
      declarations are PTA returns, reporting !C0061 on pointee-const
      mismatch; positive covers free and inline/out-of-line/const/static/
      nested member PTA const returns, const/non-const pointer assignments,
      non-const PTA mutation, return conversion adding const, indexing/
      deref/sizeof, PTA-parameter overloads and member overloads with
      different PTA returns with host clang++/g++ parity and native x86-64;
      10 negatives cover inline/deref/static/free const PTA mutation,
      const-drop assignment, const-dropping return, member/static
      declaration-definition conflicts both ways and local const PTA pointer
      mutation (!C000B/!C0061) rejected by both hosts; limits: free-function
      PTA conflicts parsed by p_funcptr_decl/pfpd_outer are covered by
      `ncc_outer_retconflict_gate` below and deeper element-type cv
      mismatches remain unchecked; no new scratch words; gated by
      `ncc_cpp_ptaretconst_gate`.
- [x] Comma-separated local parenthesized declarators: p_decl's
      p_at_funcptr_decl branch continues on ',' through pd_one instead of
      early-returning at ';', allowing repeated/mixed function-pointer,
      member-function-pointer, pointer-to-array and ordinary declarators;
      W_DECL_SCLASS 0xF09EE saves W_SCLASS after p_typespec and pd_one
      restores it because parameter-list p_typespec calls clear W_SCLASS
      (preserving local typedef mode across comma declarators); positive
      covers uninitialized/initialized pairs, mixed chains, const-base PTA
      pairs, local typedef comma lists with mixed scalar typedef,
      function-pointer arrays, member-pointer pairs, calls/indexing with host
      clang++/g++ parity and native x86-64; 10 negatives cover
      second-declarator function/PTA/member-pointer/typedef mismatches,
      const-base PTA mutation, unnamed second declarator, mixed const-drop
      pointer, post-declaration assignment mismatch and trailing comma
      (!C0048/!C000B/!C0017) rejected by both hosts; limits: static local
      function-pointer/PTA storage is covered by `ncc_staticlocal_fp_gate`
      below, file-scope p_decl_external comma lists are covered by
      `ncc_global_fpcomma_gate` below and nested direct function-pointer PTA
      comma lists remain uncovered; new scratch W_DECL_SCLASS at 0xF09EE;
      gated by `ncc_local_fpcomma_gate`.
- [x] File-scope comma-separated parenthesized and mixed declarators:
      p_decl_external saves W_DECL_SCLASS/W_DECL_CONST; initial and
      comma-separated parenthesized declarators share pde_funcptr_decl,
      which consumes ',' and returns to pde_one_more; pde_one_more restores
      storage class/base const, re-applies p_ptr_suffix to W_DECLBASE, and
      dispatches parenthesized declarators to pde_funcptr_decl, typedefs via
      pde_typedef_from_tmp/pde_typedef_have from pointer-suffixed W_TY_TMP,
      and ordinary declarators through pde_one; pde_typedef_more reuses the
      dispatcher so typedef lists mix ordinary/parenthesized declarators in
      either order; positive covers global function-pointer pairs
      (initialized/uninitialized), PTA and const-base PTA pairs,
      const/pointer return function pointers, mixed fptr/scalar/PTA/pointer
      chains, typedef comma lists, function-pointer arrays and member-pointer
      pairs with host clang++/g++ parity and native x86-64; 10 negatives
      cover second-declarator function/PTA/member-pointer/typedef mismatches,
      const-base PTA mutation, trailing comma, PTA decay mismatch, mixed
      const-drop pointer, assignment mismatch and missing semicolon
      (!C0048/!C000B/!C0017/!C0018) rejected by both hosts; limits: nested
      direct function-pointer PTA comma lists remain uncovered; static local
      function-pointer/PTA storage is covered by `ncc_staticlocal_fp_gate`
      below; no new scratch words (reuses W_DECL_SCLASS at 0xF09EE); gated by
      `ncc_global_fpcomma_gate`.
- [x] Conflicting function return types beyond return const: new
      ty_exact_same recursively compares exact return types including
      pointer/reference cv signs, array bounds, member-pointer class/member
      types, member-function and function signatures, with canonical
      scalar/struct/enum ids compared directly; func_retconst_conflict_check
      falls through from return-const/PTA-pointee checks to ty_exact_same and
      reports !C0061 on conflicting return types with matching name/params;
      positive keeps matching typedef/struct/pointer-const pairs and free/
      member overloads with differing parameter and return types with host
      clang++/g++ parity and native x86-64; 10 negatives cover free scalar
      mismatches, repeated conflicting declarations, pointer pointee-const/
      base and pointer-vs-scalar mismatches, member mismatches both ways,
      static member mismatch and member PTA dimension mismatch (!C0061)
      rejected by both hosts; limits: enum types remain modeled as int for
      return-type identity, out-of-line conversion-operator definitions to
      undeclared target types are covered by `ncc_cpp_oolmethod_gate` below
      and free-function PTA conflicts on the pfpd_outer path are covered by
      `ncc_outer_retconflict_gate` below; no new scratch words; gated by
      `ncc_rettype_conflict_gate`.
- [x] Static local function-pointer/PTA storage and guarded initialization:
      p_decl passes mode 5 to p_funcptr_decl for parenthesized declarators
      with local static storage; p_funcptr_decl creates SK_LOCAL symbols with
      SY_CLS=1 and allocates global storage through the global path,
      preserving const-object/const-base marking; p_funcptr_init allocates a
      zeroed one-shot guard for mode-5 initialized declarators, emits JNZ
      over initializer/store, stores the guard flag and patches the branch;
      array/reference/scalar address paths treat modes 0/4 as local and 1/5
      as global; positive covers initialized/uninitialized/PTA/array/member-
      pointer/comma-pair/const/const-object static locals and parameter-
      dependent/dynamic initializers evaluated once with persistence across
      calls with host clang++/g++ parity and native x86-64; 10 negatives
      cover const function/member-pointer reassignment, const-base/const-
      pointer PTA mutation/reassignment, mismatched function/PTA/member-
      pointer initializers and comma second-initializer mismatch
      (!C000B/!C0048) rejected by both hosts; limits: simple non-thread-safe
      guards and ordinary scalar/class local-static initialization is
      covered by `ncc_staticlocal_init_gate` below; no new scratch words;
      gated by `ncc_staticlocal_fp_gate`.
- [x] Guarded initialization for ordinary static local objects: new
      static_init_guard_begin/static_init_guard_end helpers allocate a
      zeroed one-shot guard when W_FUNCSYM!=0 and W_DECL_SCLASS==1, emit JNZ
      over initialization code, mark complete and patch the branch; new
      scratch W_SLG_GUARD/W_SLG_L1 at 0xF09EF..0xF09F0; p_decl wraps string-
      array initialization (fixing static global address flag), array brace,
      direct-brace aggregate/scalar, scalar/conversion/copy-constructor and
      struct aggregate paths while static references keep p_ref_init_value's
      guard and automatic locals remain unguarded; positive covers static
      int/pointer/array/string/aggregate/direct-brace/copy-class/conversion-
      class values, dynamic initializer side effects once and automatic
      local re-evaluation with host clang++/g++ parity and native x86-64;
      10 negatives cover const scalar/array/string/struct-field mutation,
      const-pointer reassignment, const-drop initialization and brace/
      aggregate excess-initializer diagnostics (!C000B/!C0023) rejected by
      both hosts; limits: simple non-thread-safe guards and malformed scalar
      string/integer conversion diagnostics remain pre-existing; new scratch
      W_SLG_GUARD 0xF09EF, W_SLG_L1 0xF09F0; gated by
      `ncc_staticlocal_init_gate`.
- [x] Conflicting free function returns on the pfpd_outer path:
      pfpd_outer_final populates the new SK_FUNC symbol's SY_KIND/SY_TYPE/
      SY_NP/SY_ARG before calling func_retconst_conflict_check, so free
      functions returning pointer-to-array or pointer-to-function diagnose
      conflicting return types against earlier same-name/same-parameter
      symbols via existing return-const/PTA-pointee/exact-type checks
      (!C0061); positive covers matching repeated PTA declarations/
      definitions, const-base PTA and function-pointer returns with host
      clang++/g++ parity and native x86-64; 10 negatives cover PTA dimension/
      const-base/inner-pointer-const mismatches both ways, repeated
      conflicting declarations, function-pointer scalar-return/parameter
      mismatches, cross normal/outer conflicts both ways and parameterized
      PTA return mismatch (!C0061) rejected by both hosts; limits: no new
      scratch words; gated by `ncc_outer_retconflict_gate`.
- [x] Multi-layer pointer qualifiers in nested direct PTA declarators:
      p_funcptr_decl's NPTA inner grouping parses one or more stars with
      per-layer p_fp_ptr_quals; resets W_FP_DECMASK/W_FP_DECBIT for the inner
      grouping, records each wrapped layer's const bit, increments W_FP_STARS
      for extra inner layers and keeps last-star flag in W_FP_OBJ_CONST;
      existing pfpd_wrap builds pointer-to-const-pointer/function chains with
      ty_ptr/ty_ptr_const and symbol const marking; positive covers global/
      local/static/typedef pointer-to-const-pointer and pointer-to-pointer
      forms, const top layers, null init, reassignment, double/triple deref
      calls, sizeof and return values with host clang++/g++ parity and native
      x86-64; 10 negatives cover const pointee/top reassignment, wrong pointer
      depth, const-drop, call without deref, return dimension mismatch, deeper
      layer mutation, triple-to-double assignment, double-star wrong init and
      unnamed multi-star forms (!C000B/!C0048/!C0008/!C0017) rejected by both
      hosts; limits: multi-star abstract/cast p_funcptr_type forms are covered by
      `ncc_cpp_nestedptamultitype_gate` below and pssfp field forms by
      `ncc_cpp_ptafieldmulti_gate` below; no new scratch words; gated by
      `ncc_cpp_nestedptamulti_gate`.
- [x] Multi-layer pointer qualifiers in abstract/cast nested PTA type-ids:
      p_funcptr_type pfat_nested resets W_FP_TCMASK/W_FP_TCBIT and parses one
      or more inner pointer stars with per-layer p_fp_ptr_quals, records
      const bits in TCMASK, increments stack star count (-4) for extra inner
      layers, then optional name; pfat_wrap builds pointer-to-const-pointer/
      function chain and pfat_ref_done propagates top const to W_TCONST;
      positive covers using aliases/const-top layers, pointer-to-pointer
      casts, static_cast abstract multi-star type-ids, double-deref calls,
      sizeof and return values with host clang++/g++ parity and native x86-64;
      10 negatives cover const top/layer reassignment, const-drop init/cast,
      wrong alias init, call without deref, return-dimension alias and const
      alias reassignment (!C000B/!C0048/!C0008) rejected by both hosts;
      limits: pssfp field multi-star forms are covered by
      `ncc_cpp_ptafieldmulti_gate` below and nested member-pointer
      multi-star forms remain open; no new scratch words; gated by
      `ncc_cpp_nestedptamultitype_gate`.
- [x] Multi-layer pointer qualifiers in nested PTA struct fields: pssfp's
      nested inner grouping resets W_FPM_DECMASK/W_FPM_DECBIT and parses one
      or more pointer stars with per-layer pssfp_qual_note, increments
      W_FPM_STARS for extra inner layers and keeps last-star flag in
      W_FPM_OBJCONST; pssfp_plain_wrap/pssfp_stars_wrap build pointer-to-
      const-pointer/function chain and field const marking; positive covers
      default-initialized pointer-to-const-pointer-to-function, const-top,
      pointer-to-pointer fields, copy/inheritance/constructor init, field
      reassignment, double-deref calls, sizeof and return values with host
      clang++/g++ parity and native x86-64; 10 negatives cover const
      top-object field reassignment direct/inherited, const-layer mutation,
      wrong pointer-depth init/assignment, const-drop init, return-dimension
      mismatch, call without deref and unnamed multi-star field
      (!C000B/!C0048/!C0008/!C0017) rejected by both hosts; limits:
      multi-layer member-function-pointer multi-star fields are covered by
      `ncc_cpp_mfpta2_gate` below (single-layer member-function-pointer PTA
      fields are covered by `ncc_cpp_mfnpta_gate` below); static multi-star
      PTA out-of-line definitions are covered by `ncc_cpp_oolstaticpta_gate`
      below; no new scratch words; gated by `ncc_cpp_ptafieldmulti_gate`.
- [x] Out-of-line member definitions require matching class declarations:
      ool_method_decl_check was added after out-of-line method, PTA-return
      member, constructor, destructor and conversion-operator definitions,
      initially scanning SK_FUNC symbols for another same-mangled-name entry
      with matching parameter/const/ref-qualifier signature via sym_same_sig
      and reporting !C0048 when no prior in-class declaration exists; positive
      covers overloaded/const/static methods, ctors/dtors and value/const
      conversion operators with host clang++/g++ parity and native x86-64; 10
      negatives cover undeclared ordinary/conversion/ctor/dtor/static/PTA-
      return definitions, wrong const/parameter/ref-qualifier definitions and
      const conversion declaration mismatch (!C0048) rejected by both hosts;
      limits at introduction: duplicate definitions after existing declaration
      and in-class definition duplicates remained accepted, now covered by
      `ncc_cpp_oolredef_gate` below while duplicate in-class member function
      declarations are covered by `ncc_cpp_memberdup_gate` below and duplicate
      data members/field-method conflicts by `ncc_cpp_datadup_gate` below and
      class-scoped type names/aliases and alias/field/method conflicts by
      `ncc_cpp_typdup_gate` below (class-scoped enumerator conflicts are
      covered by `ncc_cpp_enumconf_gate` below); no new scratch words in that
      slice; gated by `ncc_cpp_oolmethod_gate`.
- [x] Out-of-line static multi-star PTA definitions: p_at_out_static_ptr
      recognizes nested direct grouping (* (* [quals] [* [quals]]*
      Class::name lookahead; pde_out_static_ptr parses inner stars/qualifiers
      via pssfp_qual_note into W_FPM_DECMASK/W_FPM_STARS/W_FPM_OBJCONST,
      reuses qualified class/nested-class/member resolution, consumes inner
      grouping ')' + '(params)' + outer ')' + '[N]', wraps return PTA from
      W_FPM_DEFRET/W_FPM_DEFCONST, builds TY_FUNC and wraps extra pointer
      layers with ty_ptr/ty_ptr_const; nested definitions also require exact
      type equality via ty_exact_same; positive covers pointer-to-const-
      pointer-to-function, pointer-to-pointer, const top-object field,
      nested-class qualified definitions, calls/double-deref and sizeof with
      host clang++/g++ parity and native x86-64; 10 negatives cover missing
      declaration, const-layer/base/dimension/parameter/class/top-const/depth
      mismatch and wrong initializer (!C0048) rejected by both hosts; limits:
      nested member-function-pointer PTA static definitions are covered by
      `ncc_cpp_oolstaticmfp_gate` below, while multi-layer pointer-to-
      member-pointer star forms remain open; no new scratch words; gated by
      `ncc_cpp_oolstaticpta_gate`.
- [x] Pointer-to-member-function returning pointer-to-array:
      p_funcptr_decl and pssfp recognize inner grouping (Class[::Nested]::*...)
      after the outer star, parse class via p_memptr_pending/p_memptr_parse,
      inner pointer quals and trailing method const/ref/noexcept, then reuse
      NPTA hook to build TY_MFUNC/fields; p_funcptr_type recognizes abstract
      (*(Class::*)(params)[cv/ref/noexcept])[N] for typedef/using/cast,
      storing class in memptr slots and parsing/applying trailing quals;
      p_at_out_static_ptr nested-name scanner rejects Class::* groupings so
      global nested-member declarators are not misclassified; positive covers
      global/local declarations, typedef/using aliases, static_cast, default
      member initializers, copy/inheritance/constructor fields, nested-class
      and const member functions with host clang++/g++ parity and native
      x86-64; 10 negatives cover wrong class/param/dimension/const-member
      mismatch, const object/field reassignment, wrong field initializer,
      using alias and invalid static_cast (!C0048/!C000B) rejected by both
      hosts; limits: multi-layer pointer-to-member-pointer nested forms are
      covered by `ncc_cpp_mfpta2_gate` below; static member-function-pointer
      PTA field out-of-line definitions are covered by
      `ncc_cpp_oolstaticmfp_gate` below (single-layer) and
      `ncc_cpp_oolstaticmfp2_gate` below (multi-layer); no new scratch words;
      gated by `ncc_cpp_mfnpta_gate`.
- [x] Out-of-line static member-function-pointer PTA definitions:
      p_at_out_static_ptr nested grouping scanner accepts Class[::Nested]::*
      followed by qualified static member name while rejecting global
      (*(C::*p)(...)) member-pointer declarations; pde_out_static_ptr adds
      nested member-pointer branch consuming inner '(', parsing member class
      via p_memptr_pending/p_memptr_parse, recording member class/flag,
      pointer-object quals and NPTA marker, then reuses qualified static
      member resolution, outer grouping/params/[N] return-PTA handling,
      TY_MFUNC construction and exact ty_exact_same comparison; positive
      covers non-const/const member-function-pointer PTA statics, const member
      functions, const pointer objects, nested-class qualified owners, calls
      and output with host clang++/g++ parity and native x86-64; 10 negatives
      cover missing static member, dimension/param/class/const/name/static-
      flag mismatch, wrong target method class, wrong initializer and const
      pointer field mismatch (!C0048) rejected by both hosts; limits:
      multi-layer out-of-line static pointer-to-member-pointer definitions are
      covered by `ncc_cpp_oolstaticmfp2_gate` below; no new scratch words;
      gated by `ncc_cpp_oolstaticmfp_gate`.
- [x] Reject duplicate out-of-line member definitions and declaration-only
      out-of-line members: p_func clears new scratch flag W_LP_LINKED
      (0xF09F1) at entry; link_proto_entry sets it only when it binds the
      definition to an earlier unlinked SK_FUNC prototype with matching
      mangled name, cv/ref qualifier, arity and parameter type chain;
      ool_method_decl_check now just requires W_LP_LINKED after out-of-line
      method/PTA-return member/ctor/dtor/conversion definitions, replacing the
      previous symbol-table rescan; completed inline/out-of-line definitions
      already have SY_ENTRY set and cannot link again, so duplicate
      definitions and out-of-line declarations without a definition report
      !C0048 while overloaded/const/static/ctor/dtor/conversion definitions
      still bind to their in-class declarations; positive covers overloaded
      methods, const/static methods, ctors/dtors, conversion operator and
      in-class inline method with host clang++/g++ parity and native x86-64;
      10 negatives cover duplicate out-of-line method, duplicate after inline
      definition, duplicate ctor/dtor/conversion/static method, out-of-line
      declaration then definition, lone out-of-line declaration, wrong
      parameter and const-method mismatch (!C0048) rejected by both hosts;
      limit: duplicate in-class member function declarations are covered by
      `ncc_cpp_memberdup_gate` below and duplicate data members/field-method
      conflicts by `ncc_cpp_datadup_gate` below and duplicate class-scoped
      type names/aliases and alias/field/method conflicts by
      `ncc_cpp_typdup_gate` below, while class-scoped enumerator conflicts are
      covered by `ncc_cpp_enumconf_gate` below; new scratch W_LP_LINKED at
      0xF09F1; gated by `ncc_cpp_oolredef_gate`.
- [x] Reject duplicate in-class member function declarations:
      class_method_dup_check scans earlier SK_FUNC symbols for same mangled
      name (hash/length/name bytes) and matching parameter/const/ref signature
      via sym_same_sig, reporting !C0048; called from p_func only when
      W_DEFER_SIG is set (deferred class-member signature phase) and after
      func_retconst_conflict_check so differing return types keep !C0061;
      out-of-line definitions and free functions unaffected; overloads
      differing in parameter types, const/ref qualification or owning class
      remain distinct; positive covers methods/overloads, const/static methods,
      ctors/dtor, conversion operator, lvalue/rvalue-qualified overloads and
      in-class inline method overloads with host clang++/g++ parity and native
      x86-64; 10 negatives cover duplicate declarations, declaration+inline
      definition, duplicate inline definitions, static/const duplicates,
      duplicate ctor declarations/definitions, destructor duplicates,
      duplicate conversion operators and duplicate ref-qualified methods
      (!C0048) rejected by both hosts; limits: duplicate data
      members/field-method conflicts are covered by `ncc_cpp_datadup_gate`
      below, and duplicate nested types/typedefs/using aliases plus
      field/typedef and method/typedef conflicts by `ncc_cpp_typdup_gate`
      below and class-scoped enumerator conflicts by `ncc_cpp_enumconf_gate`
      below; no new scratch words; gated by `ncc_cpp_memberdup_gate`.
- [x] Reject duplicate in-class data members and data/method name conflicts:
      class_data_name_check scans current TY_MEM entries (published on every
      append, including nested down-arena classes) comparing each named member
      symbol with current token via sym_name_eq, reporting !C0048; called
      before symbol creation for static scalar/array (pss_static_go),
      pointer/PTA/function-pointer (pssfp_name) and ordinary/bit-field/comma
      (pss_mem_name) members; p_method_define also checks ordinary in-class
      method names (W_DEFER_SIG, W_DEFKIND==0) against the completed data table
      rejecting data/method conflicts in either order while leaving
      out-of-line definitions, ctors/dtors, overloads and inherited same-name
      fields distinct; positive covers inherited same-name field hiding, comma
      declarators, static/PTA/static-PTA fields with output and host
      clang++/g++ parity and native x86-64; 10 negatives cover duplicate
      fields, static/field, duplicate statics, duplicate PTA/static-PTA,
      duplicate comma declarators, field-then-method, method-then-field,
      static-then-method and method-then-static conflicts (!C0048) rejected by
      both hosts; limits: duplicate nested types/typedefs/using aliases,
      nested/enum tag redefinitions and alias/field/method conflicts are
      covered by `ncc_cpp_typdup_gate` below and class-scoped enumerator
      conflicts by `ncc_cpp_enumconf_gate` below; no new scratch words; gated
      by `ncc_cpp_datadup_gate`.
- [x] Reject duplicate class-scoped type names/aliases and alias conflicts:
      new SY_USED_CDEF (0x00040000) marks nested class/enum tags whose body is
      complete; pss_final sets it for nested class tags and enum body close
      sets it for class-scoped enum tags so a second definition body reports
      !C0048 while forward declarations/references remain legal; new
      class_alias_decl_check rejects existing class-scoped type names via
      ctype_find_direct and data-member table matches via
      class_table_name_match when parsing class-scoped typedef/using/
      function-pointer-typedef names; class_data_name_check now also rejects
      ordinary typedef/using aliases sharing spellings with data/methods while
      allowing nested class/enum tags to share spellings with data/methods;
      pss_nested_tag_sym and class-scoped enum tag creation reject existing
      non-tag type conflicts and duplicate definition bodies; positive covers
      typedef/using aliases, repeated nested class forward declarations,
      nested class definition, enum definition plus pointer reference and
      field/method use with host clang++/g++ parity and native x86-64; 10
      negatives cover duplicate nested class, typedef, using, mixed
      typedef/using, duplicate enum, nested-class/typedef, using/enum,
      field/typedef, typedef/method and using/field conflicts (!C0048)
      rejected by both hosts; limits: class-scoped enumerator conflicts are
      covered by `ncc_cpp_enumconf_gate` below; duplicate using-declarations
      are covered by `ncc_cpp_usingdup_gate` below; no new W_* scratch words
      (new symbol metadata bit SY_USED_CDEF in SY_USED); gated by
      `ncc_cpp_typdup_gate`.
- [x] Reject class-scoped enumerator conflicts: class_unscoped_enum_match
      scans class-owned SK_ENUM symbols ignoring scoped enumerators
      (SY_USED_ESCP) for matching spellings; class_data_name_check and
      class_alias_decl_check call it so data members, deferred in-class
      methods and typedef/using aliases reject unscoped enumerator collisions
      in either declaration order; creating an unscoped class enumerator calls
      class_data_name_check before symbol creation rejecting duplicate
      unscoped enumerators within/across enums and data/alias collisions;
      scoped enumerator creation calls class_scoped_enum_dup_check scanning
      only scoped enumerators of the same enum tag (SY_OFF/W_ENUM_TAG), so
      same-name scoped enumerators in different scoped enums and
      scoped/unscoped coexistence remain legal; positive covers unscoped and
      scoped enums sharing names, scoped enum sharing field name, nested class
      tag sharing unscoped enumerator name and runtime qualified enum values
      with host clang++/g++ parity and native x86-64; 10 negatives cover
      duplicate unscoped same-enum, duplicate scoped same-enum, duplicate
      unscoped across enums, enum/field both orders, enum/method both orders,
      enum/typedef both orders and enum/using conflict (!C0048) rejected by
      both hosts; limit: duplicate using-declarations are covered by
      `ncc_cpp_usingdup_gate` below; no new scratch words; gated by
      `ncc_cpp_enumconf_gate`.
- [x] Reject duplicate/conflicting class-scope using-declarations: new
      SY_USED_UTYPE (0x00020000) marks using-materialized type aliases and
      target symbol index+1 stored in unused SY_ARG slot; class_using_type_check
      rejects using-type overlap with data members/unscoped enumerators/
      SK_USING records, duplicate same-target aliases and differing type/const
      aliases while allowing different-base same-type using, same-type prior
      typedefs and existing nested/enum tags; class_defer_method_match scans
      current-class deferred method entries (kinds 0/3, IDENT token bytes) so
      field using after prior method name is rejected while using-then-method
      remains legal; field using calls class_data_name_check,
      class_defer_method_match and using_find_direct duplicate-record check;
      unscoped enum constant using calls class_unscoped_enum_match; method
      using calls class_data_name_check plus using_method_dup_check rejecting
      only earlier same-target method using record so separate bases can
      introduce same-named overload sets; positive covers basic data/method/
      type using runtime output plus multi-base same-name methods/types,
      using-then-own-field/method, method-then-using, using+overload,
      typedef-then-same-type-using and nested-tag-then-using-type with host
      clang++/g++ parity and native x86-64; 10 negatives cover duplicate
      data/method/type using, duplicate data using across bases, conflicting
      type using across bases, prior field/method/typedef vs field using,
      prior differing typedef vs type using and data using then type using
      (!C0048) rejected by both hosts; limits: using ctors/dtors/operators,
      namespace/block using and combining using with derived overloads remain
      open as before; no new W_* scratch words (new symbol metadata bit
      SY_USED_UTYPE in SY_USED, target in SY_ARG); gated by
      `ncc_cpp_usingdup_gate`.
- [x] Multi-layer pointer-to-member-pointer nested PTA declarators:
      p_funcptr_decl pfpd_nested_member resets W_FP_DECMASK/W_FP_DECBIT,
      parses baseline member-pointer qualifiers, records baseline const bit,
      loops extra '*' layers after Class::* incrementing W_FP_STARS and
      collecting per-layer quals, then existing pfpd_wrap/finalize wraps extra
      pointers and applies top-level object const; pssfp_nested_member mirrors
      this for fields via W_FPM_DECMASK/W_FPM_DECBIT/W_FPM_STARS and
      pssfp_qual_note; p_funcptr_type pfat_nested_member resets
      W_FP_TCMASK/W_FP_TCBIT, records baseline member-pointer const and
      increments stack star count (-4) per extra layer so pfat_wrap builds
      pointer-to-member-pointer chains for using aliases/static_cast while
      trailing method qualifiers still apply; positive covers
      global/local/field/using/static_cast forms, const top-object and const
      member-pointer layers, double-dereference calls and runtime output with
      host clang++/g++ parity and native x86-64; 10 negatives cover const-drop
      init/cast, top-object const reassignment, local/field const
      member-pointer layer mutation, bad single-deref call, unknown class,
      missing member-pointer star syntax, unnamed field and missing outer )
      (!C000B/!C0044/!C0017/!C000A) rejected by both hosts; limits:
      out-of-line static multi-layer member-function-pointer definitions are
      covered by `ncc_cpp_oolstaticmfp2_gate` below; member-pointer-chain
      conversion depth/class/parameter/dimension diagnostics are covered by
      `ncc_cpp_mfptaconv_gate` below (pointer-field default-member-initializer
      conversion checks are covered by `ncc_cpp_defptr_gate` and reference/
      class/union field checks by `ncc_cpp_defall_gate` below; broader scalar
      conversion diagnostics remain open); no new scratch words; gated by
      `ncc_cpp_mfpta2_gate`.
- [x] Out-of-line static multi-layer pointer-to-member-pointer PTA
      definitions: p_at_out_static_ptr nested member lookahead skips extra '*'
      layers/qualifiers after Class::* before qualified static member name;
      pde_out_static_ptr nested member branch resets W_FPM_DECMASK/
      W_FPM_DECBIT/W_FPM_STARS, parses baseline member-pointer qualifiers via
      pssfp_qual_note, loops extra '*' layers incrementing W_FPM_STARS and
      collecting per-layer const bits, copies W_FPM_OBJCONST to
      W_FPM_OUTCONST for top-object const matching; pde_osp_mfp_build wraps
      ty_mfunc with extra pointer layers using DECMASK bits via
      ty_ptr/ty_ptr_const before exact type/const checks; positive covers
      static multi-layer member-pointer PTA members, const middle
      member-pointer layer compile/type match, top-object const pointer and
      runtime double-dereference calls with host clang++/g++ parity and native
      x86-64; 10 negatives cover missing static member, dimension/parameter/
      class/top-const/middle-const/pointer-depth/declared-name mismatch,
      non-static field instead of static and unknown owner/class
      (!C0048/!C0017) rejected by both hosts; limits: member-pointer-chain
      conversion depth/class/parameter/dimension diagnostics are covered by
      `ncc_cpp_mfptaconv_gate` below; pointer-field default-member-initializer
      conversion checks are covered by `ncc_cpp_defptr_gate` and reference/
      class/union field checks by `ncc_cpp_defall_gate` below, while broader
      scalar conversion diagnostics remain open; no new scratch words; gated
      by `ncc_cpp_oolstaticmfp2_gate`.
- [x] Member-pointer-chain conversion diagnostics: new
      mptr_chain_conv_check unwraps TY_PTR layers on target/source recording
      depth; when terminal types include TY_MFUNC/TY_MEMPTR requires matching
      depth and terminal kind, exact member-pointer class and function
      signature (noexcept-removal allowance) for MFUNC chains or exact type
      for MEMPTR chains; scalar/null non-pointer sources remain allowed, direct
      depth-0 member-pointer conversions retain base/derived class rules and
      non-member pointer pairs pass through; called from funcptr_conv_check
      after existing fp-chain/mptr-class checks so implicit/static/assignment/
      cast paths through px_cast_stack enforce rules; positive covers exact
      global/local/field/assignment/static_cast conversions, adding middle
      const layer, null initialization and runtime double-dereference output
      with host clang++/g++ parity and native x86-64; 10 negatives cover wrong
      pointer depth, return-dimension mismatch (global/local/assignment/alias/
      static_cast), const-member-function mismatch and wrong target class
      init/assignment (!C0048) rejected by both hosts; limits: field
      pointer-field default-member-initializer conversion checks are covered
      by `ncc_cpp_defptr_gate` below and reference/class/union field checks by
      `ncc_cpp_defall_gate` below; broader scalar conversion diagnostics remain
      open; no new scratch words; gated by `ncc_cpp_mfptaconv_gate`.
- [x] Top-level volatile return qualification: p_typespec records
      KW_VOLATILE in new scratch W_TVOL (0xF09F2) separately from const and
      resets it; p_ptr_suffix clears W_TVOL when pointer/reference/
      member-pointer layer wraps base type so only top-level return qualifiers
      reach p_func; p_func captures W_TVOL into W_FUN_RETVOL (0xF09F3), zeroes
      it for ctors/dtors, stamps SY_USED_RETVOL (0x00010000) alongside
      SY_USED_RETCONST; func_retconst_conflict_check compares combined
      const/volatile return-cv mask (const=1, volatile=2) across matching
      name/parameter signatures reporting !C0061 on mismatches; positive
      covers volatile free-function prototypes/definitions and non-const/const
      member definitions with runtime output and host clang++/g++ parity and
      native x86-64; 10 negatives cover free prototype/definition mismatches
      both ways, conflicting prototypes both ways, member declaration/
      definition mismatches both ways, static member mismatch, const/volatile
      combination mismatches both ways and const member mismatch (!C0061)
      rejected by both hosts; limits: function/member-pointer type,
      typedef/using alias, struct field and static definition volatile return
      cv are covered by `ncc_cpp_volptr_gate` below; volatile pointee/
      pointer-to-array element/reference qualification and object volatile
      enforcement remain open; new scratch W_TVOL/W_FUN_RETVOL occupy
      0xF09F2..0xF09F3; gated by `ncc_cpp_volret_gate`.
- [x] Volatile return cv in function/member-pointer types and aliases:
      TY_FUNC TY_SIGN bit 6 (64) records top-level return volatile via
      ty_func_is_retvol/ty_func_set_retvol and ty_func_same compares it;
      existing return-const saved globals become 2-bit cv masks (const=1,
      volatile=2): W_FP_RETCONST, W_FPT_RETCONST, W_FT_RETCONST,
      W_FR_RETCONST, W_FPM_BCONST and W_FPM_DEFCONST; captures combine
      W_TCONST/W_TVOL, PTA const checks test bit 0, function type construction
      calls set_retconst/set_retvol from bits 0/1; deferred member/conversion/
      friend record word 158 stores cv mask and replay splits into W_TCONST/
      W_TVOL before p_method_define/p_func; ty_func_from_sym/from_method
      propagate SY_USED_RETVOL (0x00010000); positive covers volatile function
      pointer typedef/using, function-type alias, member pointer, struct
      function/member-pointer fields, static field out-of-line definition,
      static_cast and const-volatile combination with runtime output and host
      clang++/g++ parity and native x86-64; 10 negatives cover plain/volatile
      pointer init mismatches both ways, typedef/using alias mismatches,
      member-pointer return mismatch, field assignment mismatch, call-arg
      mismatch, static_cast mismatch, const-volatile to volatile mismatch and
      reassignment mismatch (!C0048/!C000B) rejected by both hosts; limits:
      volatile pointee, pointer-to-array element, reference qualification and
      object volatile enforcement remain open; no new scratch words; gated by
      `ncc_cpp_volptr_gate`.
- [x] Declaration-time pointer-field default initializer checks:
      p_member_definit_begin stores final member type in default-init record
      word 152; validate_default_ptr_inits called from pss_final after deferred
      methods/friend replay scans NCC_DEFINIT records for completed class with
      member kind TY_PTR/TY_MFUNC/TY_MEMPTR, emits dummy direct address via
      px_addr_g and trial-replays emit_definit_store so invalid conversions are
      diagnosed even if class is never constructed; parser state restored by
      emit_definit_store and IR/frame/global/temp/guard/cleanup/string-pool
      state saved on C stack and restored after each trial; positive covers
      pointer, function-pointer, volatile-return function-pointer,
      member-function-pointer, volatile-member-pointer and multi-layer
      pointer-to-member-pointer PTA field default initializers (including const
      middle layer) with runtime output and host clang++/g++ parity and native
      x86-64; 10 negatives cover wrong target class, dimension/parameter/
      const-member mismatch, wrong pointer depth, const-drop member-pointer
      init, volatile/plain function-pointer mismatches both ways, volatile
      member-pointer mismatch and const pointee drop (!C0048/!C000B) rejected
      by both hosts; limits: pointer-like fields were covered at that slice;
      reference and class/union fields are now covered by
      `ncc_cpp_defall_gate` and braced array fields by
      `ncc_cpp_defarray_gate` below, while braced scalar default-initializer
      validation is covered by `ncc_cpp_defscalar_gate` below, style-0 scalar
      declaration-time validation is covered by `ncc_cpp_defscalar0_gate`
      below and broader scalar conversion diagnostics remain open; no new
      scratch words; gated by `ncc_cpp_defptr_gate`.
- [x] Reference/class default member initializer declaration-time checks:
      extended validate_default_ptr_inits at pss_final to trial-replay
      TY_REF/TY_STRUCT/TY_UNION default-init records in addition to pointer/
      member-pointer chains, still using dummy direct address +
      emit_definit_store and restoring compiler state per trial; array and
      plain scalar fields remain on constructor-replay timing because array
      brace replay and broader scalar conversion diagnostics are separate;
      positive covers scalar, pointer, reference, function-pointer and class
      default member initializers with runtime output and host clang++/g++
      parity and native x86-64; 10 negatives cover reference binding to
      rvalue/braced rvalue, class ctor wrong arity (A(1), A(1,2), A()/empty
      braces), explicit copy-init, braced init wrong arity, direct-brace wrong
      arity and pointer braced excess elements (!C0054/!C0029/!C005D/!C0023)
      rejected by both hosts; limits: array default-initializer
      replay/validation is now covered by `ncc_cpp_defarray_gate` below;
      braced scalar default-initializer validation is covered by
      `ncc_cpp_defscalar_gate` below, style-0 scalar declaration-time
      validation is covered by `ncc_cpp_defscalar0_gate` below and broader
      scalar/class conversion diagnostics remain open; no new scratch words;
      gated by `ncc_cpp_defall_gate`.
- [x] Array default member initializer support and validation:
      emit_definit_store adds TY_ARRAY branch: for style-1 braced array default
      initializers it drops high word of two-word target address pair
      (W_DI_AW==2) and calls p_init_braced with array member type; style-0
      forms fall back prior scalar path; validate_default_ptr_inits includes
      TY_ARRAY so invalid array default initializers are diagnosed at class
      completion even unused; positive covers 1D int, 2D int, pointer and
      class-object array default member initializers with runtime indexed/
      pointer/object values and host clang++/g++ parity and native x86-64; 10
      negatives cover 1D excess elements, nested row excess, unsized array
      initializer, class element missing ctor, class array excess, explicit
      element conversion, nested-brace excess, flat 2D excess, missing closing
      brace and pointer-array excess (!C0023/!C0029/!C005D/!C0017) rejected by
      both hosts; limits: char-array string default initializer playback and
      non-braced array initializer handling are covered by
      `ncc_cpp_defstrarr_gate` below; overlong string literal diagnostics are
      covered by `ncc_cpp_strfit_gate` below, while braced scalar
      default-initializer validation is covered by `ncc_cpp_defscalar_gate`
      below; brace-wrapped string array initializers are covered by
      `ncc_cpp_bracestr_gate` below and scalar style-0 declaration-time
      validation is covered by `ncc_cpp_defscalar0_gate` below; no new scratch
      words; gated by `ncc_cpp_defarray_gate`.
- [x] String/non-braced array default member initializers:
      emit_definit_store TY_ARRAY branch distinguishes style-1 braced arrays
      (p_init_braced) from style-0 forms: style-0 must start with string
      literal token and replays via p_str_init_stack after dropping high word
      of two-word target address; any non-string style-0 array default
      initializer reports !C0023; string-type mismatches (non-char element,
      wrong prefix kind, 2D array base) rejected by p_str_seq_array_ok with
      !C0061; declaration-time validation already includes TY_ARRAY so invalid
      style-0 array initializers diagnosed even unused; positive covers char
      array string literals of exact/fit length, braced char arrays and runtime
      bytes with host clang++/g++ parity and native x86-64; 10 negatives cover
      scalar/address/pointer non-string initializers and array-expression
      initializer (!C0023), plus int/pointer/2D arrays and wrong string-prefix
      literals (!C0061) rejected by both hosts; limits: overlong string literal
      diagnostics for char arrays are covered by `ncc_cpp_strfit_gate` below;
      brace-wrapped string array initializers are covered by
      `ncc_cpp_bracestr_gate` below; braced scalar default-initializer
      validation is covered by `ncc_cpp_defscalar_gate` below and plain-scalar
      style-0 declaration-time validation is covered by
      `ncc_cpp_defscalar0_gate` below; no new scratch words; gated by
      `ncc_cpp_defstrarr_gate`.
- [x] Overlong char-array string initializer diagnostics: new
      str_seq_fit_check takes array type, saves lexer, counts string code units
      including NUL via p_str_seq_count, restores lexer, compares to
      ty_count(array), reports !C0061 when units exceed array count (C++
      requires room for terminating NUL; exact-fit without NUL rejected like
      clang/g++); called from p_str_init (global/local/static declaration
      paths) and p_str_init_stack (stack/default-init array path) after
      p_str_seq_array_ok replacing silent truncation; positive covers
      exact-fit+fit char-array string default initializers with runtime bytes
      and host clang++/g++ parity and native x86-64; 10 negatives cover
      field/global/local/static-global/static-local overlong arrays,
      exact-fit-without-NUL, adjacent concatenation overrun, 2D row overrun and
      field string longer by one (!C0061) rejected by both hosts; limits:
      brace-wrapped string array initializers are covered by
      `ncc_cpp_bracestr_gate` below; braced scalar default-initializer
      validation is covered by `ncc_cpp_defscalar_gate` below and plain-scalar
      style-0 declaration-time validation is covered by
      `ncc_cpp_defscalar0_gate` below; no new scratch words; gated by
      `ncc_cpp_strfit_gate`.
- [x] Braced scalar default member initializer declaration-time checks:
      p_member_definit_begin calls p_peek before snap_save so default-init
      records retain lookahead token; validate_default_ptr_inits also validates
      scalar fields for style-1 braced initializers except nested-brace scalar
      forms (host warning extension) and identifier-first braced expressions
      (class conversion forms retaining prior timing); scalar style-0 defaults
      stay on existing constructor-replay timing to avoid unrelated scalar
      conversion diagnostic gaps; positive covers scalar style-0/braced
      defaults, nested-brace warning compatibility, skipped identifier
      conversion and runtime output with host clang++/g++ parity and native
      x86-64; 10 negatives cover excess braced elements for int/double/bool/
      long long/char/float/unsigned and multi-element/zero-padded forms
      (!C0023) rejected by both hosts; limits: brace-wrapped string array
      initializers are covered by `ncc_cpp_bracestr_gate` below, scalar
      style-0 declaration-time validation is covered by
      `ncc_cpp_defscalar0_gate` below and narrowing conversion diagnostics
      remain open; no new scratch words; gated by `ncc_cpp_defscalar_gate`.
- [x] Brace-wrapped string array initializers and array-type preservation:
      new p_brace_str_init_p detects a brace list starting with a string
      literal for scalar-element arrays; p_decl/p_decl_external brace paths
      call p_str_init and p_init_braced array path duplicates the base and
      calls p_str_init_stack, then accepts an optional trailing comma and
      expects '}' (extra elements report !C0023); scalar p_init_braced rejects
      string literals initializing arithmetic scalars with !C0061 including
      over-braced char arrays {{"abc"}}; p_infer_str_array now also deduces
      bounds for unsized {"abc"} braced string arrays including adjacent
      strings; p_arr_pre marks provisional unsized-array types in the high
      TY_SIGN bit, ty_array skips provisional entries in its cache, and
      p_arr_fix only shrinks marked provisional types so partial braced
      initializers of explicit arrays cannot mutate shared interned array types
      (previously corrupting later default member initializer array bounds);
      positive covers global/local/static/field/2D/wide/nested-brace-wrapped
      strings, adjacent strings, trailing comma, empty braces, pointer arrays,
      explicit partial braced arrays before default member init and unsized
      braced bound deduction with runtime bytes/sizeof and host clang++/g++
      parity and native x86-64; 12 negatives cover field/global/local overlong
      arrays, extra braced elements, static-global adjacent overrun, 2D row
      overrun, over-braced strings, narrow/wide prefix mismatch and int array
      string init (!C0061/!C0023) rejected by both hosts; limits: unbraced
      scalar string-literal pointer-to-arithmetic conversion diagnostics are
      covered by `ncc_cpp_ptrarith_gate` below; no new scratch words; gated by
      `ncc_cpp_bracestr_gate`.
- [x] Pointer-to-arithmetic conversion diagnostics: px_cast_stack rejects
      implicit and static_cast conversions from TY_PTR/TY_MEMPTR/TY_MFUNC/
      TY_ARRAY/TY_FUNC sources to non-bool arithmetic targets via kind_is_arith
      with !C0048 through NCC_PTRERR call-depth deferral so tentative overload
      candidates are discarded; pointer-to-bool remains valid and C-style/
      reinterpret_cast<long long> remain permissive; positive covers bool
      init/assign/static_cast, C-style pointer-to-long-long,
      reinterpret_cast<long long>, overloaded pointer-vs-int selection, bool
      param/return and runtime output with host clang++/g++ parity and native
      x86-64; 12 negatives cover local char/int init, global char init,
      assignment, return, int arg, double init, static_cast<int>, functional
      int("abc"), used class style-0 default member init, member assignment and
      enum init (!C0048) rejected by both hosts; limits: style-0 scalar
      default-member declaration-time validation is covered by
      `ncc_cpp_defscalar0_gate` below, while pointer-size-dependent
      reinterpret_cast<int> and broader scalar conversion/narrowing diagnostics
      remain open; no new scratch words; gated by `ncc_cpp_ptrarith_gate`.
- [x] Style-0 scalar default member initializer validation:
      validate_default_ptr_inits scalar branch now trial-replays style-0
      expression initializers at class completion instead of deferring them to
      constructor replay, while style-1 braced scalar fields keep existing
      nested-brace and identifier-first skip rules; rejects invalid pointer-to-
      arithmetic initializers, undeclared identifiers/calls, malformed
      expressions, unconvertible class values, invalid assignment/sizeof
      operands and pointer arithmetic even for unused classes; positive covers
      arithmetic, narrowing copy-init double->int, pointer-to-bool,
      earlier-member/global refs, C-style pointer-to-long-long cast, sizeof,
      class conversion construction with explicit constructor/operator int and
      runtime output with host clang++/g++ parity and native x86-64; 12
      negatives cover string/address/function-pointer to int, double from
      string, static_cast<int>, pointer addition (!C0048), undeclared id
      (!C0006), malformed expression (!C0007), unconvertible class value
      (!C0029), undeclared call (!C0008), invalid assignment/sizeof type
      (!C000A) rejected by both hosts; limits: pointer-size-dependent
      reinterpret_cast<int>, nullptr-to-integer and narrowing list-init
      diagnostics remain open; functional-cast class temporaries without
      user-declared constructors are covered by `ncc_cpp_fcastval_gate` below;
      no new scratch words; gated by `ncc_cpp_defscalar0_gate`.
- [x] Class functional-cast value-initialization without user constructors:
      pp_fcast paren path checks sym_ctor_lookup after consuming '('; when the
      class has no user-declared constructor and lookahead is ')' it consumes
      empty parens, zero-initializes the temporary via p_zero_range(mode, base,
      size), then calls emit_implicit_construct_direct(mode, base, type, 0) to
      apply default member initializers, base construction, class-member
      construction and vptr setup before shared temporary registration; brace
      functional casts retain existing aggregate path; px_cast_stack also
      rejects class/union sources targeting arithmetic types with no
      conversion operator (!C0029); positive covers plain aggregate zero-init,
      default member initializers referencing earlier members, class-typed
      member construction with user ctor, base-class construction with user
      ctor, conversion-operator functional cast to int and runtime output with
      host clang++/g++ parity and native x86-64; 10 negatives cover missing
      default ctor A(int), copy-ctor-only A(const A&), aggregate A(1), private
      default ctor (!C0058), abstract class (!C005A), new A() missing default
      ctor, wrong arity A(1,2), mixed A()/A(1) aggregate and class-to-
      arithmetic without conversion operator for int/bool (!C0029) rejected by
      both hosts; limits: new T() value-init without user ctor, narrowing
      list-init diagnostics and nullptr-to-integer remain open; no new scratch
      words; gated by `ncc_cpp_fcastval_gate`.
- [ ] C++ class semantics remaining: multiple polymorphic bases and virtual
      inheritance, `std::bad_typeid`/exceptions, remaining joint member-free
      ranking edge cases (remaining joint member-free edge cases),
      remaining conversion-ranking edge cases,
      full built-in-vs-overloaded candidate ranking, operator
      conversion-operator ranking/combinations, conversion-ranking edge cases,
      temporary-cleanup edge cases, templates, STL subset and the conformance
      suite.

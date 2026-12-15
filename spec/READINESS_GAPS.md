# Frontier readiness gap register

Status: 2026-12-04 audit.  This is the deduplicated "everything still required"
register for the three tracks the product needs: ISO C/C++ compatibility, the
native real-model vertical (`nmodel_real_gate`), and production CPU/memory.
It complements `spec/FRONTIER_LADDER.md` (strategy) and
`spec/MASTER_TASKLIST.md` (work queue).

Legend: `[x]` gated, `[~]` partial, `[ ]` open.  **HOST** means the gate needs
hardware this dev machine does not have (it has 8 cores, 3.5 GiB RAM, and is
an aarch64 Android host running x86-64 QEMU).

## 1. ISO C / C++ track

| Item | State | Evidence / missing | Next gate |
| --- | --- | --- | --- |
| C89/C99 language + hosted names | `[x]` | M1-M62, `ncc_ctests` 57/57, `ncc_iso_c` PASS | keep green |
| 64-bit ABI (`double`, `long long`, pointers) | `[x]` | `ncc_abi_sizes`, `ncc_abi_ll`, `ncc_abi_double`, `ncc_ptr_abi` PASS; ncc is P64, TCC is ILP32 | TCC parity below |
| binary64 `printf` (`%e/%f/%g`) | `[x]` | `ncc_fmt_e`, `ncc_fmt_fg`, `ncc_fmt_f_exact`, `ncc_fmt_hi`, `f64_dtoa_gate` PASS (17+ digits, 1074-digit `%f`) | none |
| `<complex.h>` / `_Complex` | `[ ]` | excluded; needs compiler type-system and complex arithmetic | `ncc_complex_gate` |
| Variable-length arrays | `[ ]` | excluded (`__STDC_NO_VLA__`); needs parser + runtime stack allocation | `ncc_vla_gate` |
| `<stdatomic.h>`, `<threads.h>`, `<fenv.h>` | `[~]` | headers and single-threaded shims exist; no SMP atomics, real threads or rounded fenv | `ncc_smp_threads_gate` |
| Preprocessor | `[~]` | line-based; function-like macros in headers are not seen by the pre-expansion pass | `ncc_pp_full_gate` |
| Header/function coverage audit | `[ ]` | no complete C11 header/function inventory; `ncc_iso_c` covers the added C11 surface only | `ncc_header_audit` |
| Strict aliasing / effective types | `[~]` | runtime union/char/memcpy/struct views gated (`ncc_alias_gate`); no optimizer, so this is not an optimizer proof | none until an optimizer exists |
| External ELF/COFF ABI | `[ ]` | C ABI is internal; ncc does not emit linkable objects | not required for native runtime |
| TCC ABI parity | `[ ]` | TCC self-hosts and runs SQLite, but remains ILP32 while ncc is P64 | `tcc_ncc_abi_gate` |
| C++17 (classes, templates, STL, exceptions) | `[~]` | seed in NaN-native ncc: `extern "C"`, `constexpr`, `nullptr`, bool/true/false, C++ `static_assert`/`alignof`/`alignas`/`thread_local` spellings (`ncc_cpp_gate`); classes/templates/STL still open | `ncc_cpp_gate` then P1 C++17 slices |

**Bottom line:** ncc is a strong documented C subset, not full ISO C.  Full C11
would still not run llama.cpp: that needs C++17, STL, pthreads, POSIX `mmap`
and real SIMD.

## 2. `nmodel_real_gate` track

The target is one public 135M-1.1B Q4_0 model first, then 8B Q4_K_M.  Current
status: primitives and a bag-of-token tiny model, no real Transformer.

| Item | State | Evidence / missing | Next gate |
| --- | --- | --- | --- |
| GGUF/safetensors import | `[~]` | F32/F16/Q4_0/Q5_0/Q5_1/Q8_0/BF16 views plus Q4_K/Q6_K parse/copy; native ATA read and the full 272-tensor SmolLM2 load/conversion plan gated (`nmod_smol_load_gate`); Q5_K/Q8_K open | `nq4k_dot_gate`, `nq6k_gate` |
| K-quant dequantization | `[~]` | Q4_K dequant/dot/GEMV, GGUF parse/copy and nmod dispatch gated (`nq4k_gate`, `nq4k_dot_gate`, `ngguf_q4k_gate`); Q6_K dequant/dot/GEMV, GGUF dtype 14 and nmod dispatch gated (`nq6k_gate`, `nq6k_dot_gate`, `ngguf_q6k_gate`); all 32/256-weight dots are now inline unrolled native NaN (Q4_K dot 741k -> 19.6k steps, Q6_K 177k -> 26.2k); the Q4_0 SmolLM2 model now runs end-to-end, K-quant model wiring remains | `nq6k_gate` |
| Q4_1 tensors | `[~]` | dequant/dot/GEMV, single-tensor conversion, the per-tensor plan and the `nmod_gemv_gguf` mixed dispatch (Q4_0/Q4_1/Q8_0) are gated (`nq4_1_gate`, `nq4_1_dot_gate`, `ngguf_q4_1_gate`, `ngguf_plan_gate`, `ngguf_scale_gate`); the full 272-tensor SmolLM2 loader is gated (`nmod_smol_load_gate`); multi-block rows are covered by `nq_gemv_n`. SmolLM2-135M Q4_0 still uses 3x Q4_1 FFN-down tensors | `ngguf_mixed_gate` |
| Multi-token attention sublayer | `[x]` | `nmod_attn` + per-token RMSNorm/Q/K/V projections/Wo/residual (`nmod_attn_gate`, `nmod_attn_layer_gate`) | GQA/multi-head |
| GQA / multi-head | `[~]` | two-Q/one-KV, 3-Q/1-KV, multi-token 3-Q/1-KV, real-shape 9-Q/3-KV one/two-token GQA, a GQA+MLP layer, a 2-layer GQA stack, and the real SmolLM2 30-layer 9/3 GQA forward gated (`nmod_gqa2_gate`, `nmod_gqa_gate`, `nmod_gqa_mt_gate`, `nmod_gqa_9_3_gate`, `nmod_gqa_9_3_mt_gate`, `nmod_layer_gqa_gate`, `nmod_smol_forward_gate`); multi-token KV decode open | `nmod_gqa_9_3_gate` |
| Multi-block-per-row GEMV | `[x]` | `nq_gemv_n` covers 1..N 32/256-weight blocks per row (`nq_gemv_n_gate`, `nq_gemv_n_256_gate`), and `nmod_gemv_gguf_tensor` derives rows/bpr from GGUF dims (`ngguf_shape_gate`); real dim 576/1536 rows are now addressable | none |
| Layer primitives (add/scale/SiLU/SwiGLU) | `[x]` | `nmod_add`/`nmod_scale`/`nmod_silu`/`nmod_swiglu` gated (`nmodel_layer_gate`, including non-zero SiLU/SwiGLU) | none |
| Transformer layer loop | `[~]` | first single-token layer, 2-layer stack, layer over parsed GGUF records, multi-token attention+SwiGLU MLP, 2-layer/30-layer homogeneous stacks, and the real 30-layer SmolLM2 weights gated (`nmod_layer1_gate`, `nmod_layer1_gguf_gate`, `nmod_layer_mt_gate`, `nmod_smol_forward_gate`); multi-token real-model decode open | `nmodel_layer_gate` |
| Paged KV in decode | `[ ]` | `npaged` works standalone; `nmodel` does not consume it | `nmodel_paged_gate` |
| Tokenizer / chat template | `[~]` | toy 24-merge byte BPE gated; the real GPT-2/SmolLM2 49,152-token / 48,900-merge BPE, chat template, special tokens and stop sequences are missing | `nmodel_chat_gate` |
| Sampler | `[x]` | greedy, temperature/top-k, deterministic xorshift (`nmodel_gate`) | extend top-p/min-p |
| Real model fixture | `[~]` | SmolLM2-135M-Instruct Q4_0 loads and runs natively: token 1 at position 0 -> 260, matching the C oracle; all 30 layer residuals bit-exact (`nmod_smol_load_gate`, `nmod_smol_forward_gate`); multi-token transcript open (`spec/MODEL_FIXTURES.md`) | `nmodel_real_gate` |
| Benchmark | `[ ]` | first numbers on this Android host: 1,451,507,350 guest steps/token forward (10.79 steps/weight), 2,623,681,836 incl. the 92 MB native load, 0.04-0.06 tok/s; cross-ISA estimates in `spec/agents/nmod_smol.md`; native named-host runs open | `nbench_gate` |
| Serving API | `[ ]` | no TCP/IP/HTTP/SSE layer at all | `nserve_stack_gate` |

**Order:** `nq4k_dot_gate` -> `nattn_gqa_gate` -> `nmodel_layer_gate` ->
`nmodel_real_gate` -> `nmodel_paged_gate` -> `nbench_gate` ->
`nserve_stack_gate`.

## 3. CPU / memory production track

### CPU

| Item | State | Evidence / missing | Host? |
| --- | --- | --- | --- |
| Native 32/64-bit cores, parity | `[x]` | same 530,842-word guest; `core32_64_parity_gate` | no |
| AP startup + guest contexts | `[x]` | 2/4 CPUs, per-AP TSS/IST, timers/IPIs, CR3 shootdown | QEMU |
| 4096-core topology | `[x]` | `ncscale_gate` word tables/bitmaps/16 KiB stacks | simulated |
| Real 64/128/4096-core bring-up | `[ ]` | only QEMU 1/2/4 and simulation | **HOST** |
| Product-resident block cache | `[ ]` | build-time cache only; product still interprets/caches at build time | no |
| AVX-512 / AMX / NEON / RVV | `[ ]` | SSE2/AVX2 lowering only | **HOST** |
| Full 64-bit guest effective addresses | `[ ]` | ADDRH gives 4x64 MiB banks plus a few >4 GiB aliases; no true 64-bit LD/ST | no |
| GPU/NPU + IOMMU/DMA | `[~]` | `naccel_gate`/`niommu`/`nfabric` are emulated | **HOST** |
| Real-time classes, hotplug, watchdog | `[ ]` | no policy or hardware gate | **HOST** |
| Measured tokens/s, TTFT, TPOT | `[ ]` | no named-host benchmark | **HOST** |
| Hardware readiness manifest | `[x]` | `tools/hardware_readiness.sh` + gate; this host correctly reports NOT READY (aarch64, 8 cores, 3.5 GiB) | none |

### Memory

| Item | State | Evidence / missing | Host? |
| --- | --- | --- | --- |
| 5-level paging, 4 PiB/128 PiB map, 1 GiB leaves | `[x]` | `mem64_gate` PASS on a 128 MiB guest | no |
| Real >1 GiB physical access | `[x]` | 1536 MiB guest maps/writes/reads physical 1 GiB (`mem64_high_gate`) | no |
| Real >4 GiB physical memory | `[ ]` | dev host has 3.5 GiB; no real high-RAM gate | **HOST** |
| Per-NUMA 4K/2M/1G allocator, compaction, tiers | `[x]` | `nheap_gate`, `nheap_compact_gate`, `ntier_gate` | no |
| ECC/RAS, hotplug, poison, MCE | `[ ]` | no implementation or gate | **HOST** |
| 1-4 TB appliance validation | `[ ]` | virtual map only, no DRAM-scale machine | **HOST** |
| Model store / NVMe streaming / pinning | `[ ]` | `nnvme` is a block primitive; no model store vertical | no |
| 128k-1M KV at scale | `[~]` | 2 MiB paged blocks, 512-token decode window; long-context open | no |
| 16 KiB stacks at 4096 real cores | `[~]` | simulated placement only | **HOST** |
| Bandwidth/latency/NUMA benchmarks | `[ ]` | no measured numbers | **HOST** |
| Production objects/caps for weights/KV/checkpoints | `[~]` | `nmem`/`nkv`/`nagent` prototypes | no |

## 4. Execution order (local first)

1. `nq4k_dot_gate` — Q4_K dot/GEMV, exact against a scalar reference.
2. `nq6k_gate` — Q6_K dequant/dot.
3. `nattn_gqa_gate` — two heads, then 32 Q / 8 KV GQA.
4. `nmodel_layer_gate` — residual + RMSNorm + SwiGLU layer loop.
5. `nmodel_real_gate` — public 135M-1.1B Q4_0 model, pinned token transcript.
6. `nserve_stack_gate` — virtio-net, IPv4/TCP, HTTP/1.1 + SSE.
7. `nbench_gate` — named-host tokens/s, TTFT, TPOT, memory.
8. **HOST** gate — >4 GiB RAM, 8+ real cores, 64-core bring-up, AVX-512.
9. **HOST** gate — ECC/RAS/hotplug, TPM measured boot, GPU/IOMMU.

## 5. Definition of done

- **ISO C track:** every C11 header/function has a behavioral test, or a
  documented exclusion; no silent no-op shims claimed as real.
- **`nmodel_real_gate`:** one public model produces the pinned reference token
  ids through the native runtime on a named host, with tokens/s and memory.
- **CPU/memory:** the same image runs on a real >4 GiB multi-core machine
  with RAS/hotplug and a measured benchmark; QEMU/simulation is not a
  production claim.

# Frontier capability ladder

Status: strategy note, 2026-12-04.  This does not replace
`spec/FRONTIER_AI_OS.md` (scope contract) or `spec/FRONTIER_PERF.md`
(sizing).  It answers one question: what is the shortest credible path from
today's gated primitives to a system a frontier-model vendor would actually
deploy?

## 1. Verdict: primitives, not a vertical

The repository now has unusually broad **horizontal** coverage: deterministic
substrate, capabilities, agents/checkpoints, COW KV trees, scheduler/NUMA,
paged KV, speculative decoding, MoE routing, GGUF/safetensors import and a
signed native image.  Almost every primitive has an exact gate.

What does not exist is one **vertical** that a user can operate:

> load a public model, serve it through a standard API, measure tokens/s,
> checkpoint a live request, and prove the result on named hardware.

A frontier appliance needs five things at the same time: model, throughput,
API, stateful isolation, and trust.  We have prototypes of 1, 4 and 5, and
only pieces of 2 and 3.  That is why more KV-DAG variants or more
speculative-decoding variants do not increase frontier capability: they widen
a layer that has no complete path above or below it.

## 2. The wedge

Pick one opinionated product:

> **A deterministic, checkpointable inference/agent appliance.**
> 7B-70B Q4/Q8 on one node, long-context KV, capability-scoped tools,
> replayable traces, OpenAI-compatible serving, sealed weights.

This is defensible against llama.cpp/vLLM because raw throughput is not the
claim.  The claim is reproducible state: fork a live agent, replay its exact
turns, migrate it, audit every tool capability, and restore it after a crash.
Compute is the honest weakness; determinism and state are the wedge.

Non-goals for the first product: frontier training, hyperscale fabric,
multi-node collectives, GPU-throughput claims.

## 3. The ladder

Each rung is a gate, not a document.  A rung is complete only when a public
artifact runs end-to-end and the proof is reproducible.

| Rung | Capability | Acceptance gate | Today |
| --- | --- | --- | --- |
| L0 | Deterministic substrate | boot, APs, scheduler, tensor/KV primitives on native cores | **prototype gates done** (`noc_product_gate`, `qgate64*`, `nansched_mp_gate`, `nkv_gate`); real 64/128/4096-core hardware, >4 GiB physical RAM, RAS and a product block cache remain open |
| L1 | One real model forward | one public 1B-class Q4_0 GGUF produces the reference token sequence; then 8B Q4_K_M | **real text vertical done**: public SmolLM2-135M Q4_0 loads over ATA, the GGUF BPE tokenizer encodes ChatML, 30 GQA layers + the tied logits run natively, six greedy KV-decode tokens detokenize to "The capital of France is Paris" (`smol_portable_text_gate`, 780 s). `nmod_smol_forward_gate` pins token 260 and all 30 layer residuals to the C oracle; `smol_scalar_parity_gate` pins top-1/layer-0/QKV/context and the incremental prefix to the same oracle. A llama.cpp token-id cross-check remains optional provenance, not a missing runtime path. |
| L2 | Batched decode + KV | continuous batching, prefix cache, 8k context, exact parity with unbatched decode under a fixed seed | **partial**: `npaged_gate`, `nkvgen_gate`, `nspec_gate` prototypes; no batching integration |
| L3 | Serving API | raw-NaN TCP/IP + HTTP/1.1 + SSE, OpenAI-compatible chat endpoint, auth/quotas/backpressure/cancel | **missing** |
| L4 | Agent session semantics | checkpoint/fork/restore a live request, tool calls via capabilities, replay with exact divergence, crash resume | **partial**: `nagent_gate`, `nreplay_gate`, `nsym_gate`; not wired to requests/processes |
| L5 | Measured throughput | product-resident block cache + AVX2/AVX-512/AMX kernels, tokens/s, TTFT, TPOT, memory on a named host | **partial**: build-time block cache, `VDP4B4`; first NaN numbers 0.04-0.06 tok/s for SmolLM2-135M on an Android host; no product cache or native-host benchmark |
| L6 | Scale/storage | 70B Q4 streamed from NVMe, 1-4 TB RAM, 128k KV, tiering/eviction, model store | **partial**: `nnvme_gate`, `nheap`/`ntier`, `npaged`; no model-store vertical |
| L7 | Accelerator/fabric | PCIe ECAM/BARs, IOMMU/DMA, one GPU/NPU backend, measured fallback/speedup | **emulated**: `naccel_gate`, `niommu`, `nfabric_gate`; no real driver |
| L8 | Trust root | measured boot/TPM PCRs, sealed model keys, remote attestation, anti-rollback | **partial**: signed OTS manifest; development seed |

## 4. The next six gates (ordered)

1. **`nmodel_real_gate` — one real model, end to end.**
   Start with a public ~135M-1.1B Q4_0 GGUF (SmolLM2-135M or TinyLlama-1.1B).
   The probed SmolLM2-135M Q4_0 file is 30 layers, dim 576, 9 Q / 3 KV GQA
   heads, vocab 49152, and still contains Q4_1 and Q8_0 tensors, so the
   runtime also needs Q4_1 dispatch and GQA (`spec/MODEL_FIXTURES.md`).
   Load every tensor, tokenize a fixed prompt, run every layer, sample
   greedily, and compare the token ids against a pinned llama.cpp reference.
   This is the first gate that proves the model runtime is a runtime, not a
   collection of kernels.

2. **`nq4k_gate` — K-quant support.**
   Real 8B/70B GGUFs are mostly Q4_K_M/Q5_K_M/Q6_K.  Implement 256-weight
   super-block dequantization (6-bit scales/minima), then a dot/GEMV path;
   compare the dot product bit-for-bit against a scalar reference for
   Q4_K/Q6_K.  Q4_K dequant/dot/GEMV, GGUF parse/copy and nmod dispatch are gated
(`nq4k_gate`, `nq4k_dot_gate`, `ngguf_q4k_gate`); Q6_K dequant/dot/GEMV, GGUF dtype 14 and nmod dispatch are gated
(`nq6k_gate`, `nq6k_dot_gate`, `ngguf_q6k_gate`).  Every 32/256-weight dot
is now an inline unrolled native NaN body, with full-model wiring still open.

3. **`nattn_gqa_gate` — multi-head/GQA attention.**
   Two heads first (existing `nattn` contract), then 32 Q / 8 KV heads,
   per-head RoPE and KV layout, causal masks, exact softmax.  Gate that two
   independent one-head passes equal the multi-head result per head.

4. **`nmodel_layer_gate` — full layer loop.**  Add/scale/SiLU/SwiGLU primitives (including non-zero SiLU), a first
   single-token/one-head layer, a 2-layer stack, a layer over parsed GGUF
   records and a two-token attention+MLP layer and 2/30-layer multi-token stacks are gated
   (`nmodel_layer_gate`, `nmod_layer1_gate`, `nmod_layer1_gguf_gate`,
   `nmod_layer_mt_gate`);
   multi-token/GQA and the 30-layer real-model stack remain.
   Residuals, RMSNorm, SwiGLU MLP, output projection and a multi-layer stack
   over the real imported tensors.  Gate the L1 token equality again after
   each additional layer.

5. **`nserve_stack_gate` — network MVP.**
   virtio-net, ARP/IPv4, UDP and TCP, a minimal socket API, then HTTP/1.1
   request/response with SSE streaming.  Gate a native client that performs a
   chat completion against NANIX and receives streamed tokens in order.

6. **`nbench_gate` — named-hardware measurements.**
   Run the 1B and 8B gates on a named host with the exact command, report
   tokens/s, TTFT, TPOT, peak RSS/hugepage use and batch throughput.  No
   performance claim without this output.

Then: checkpoint a live request (`nagent` + `nreplay` + `npaged`), NVMe model
streaming, and finally TPM/attestation.  Accelerator work follows only after
L1-L3 are real.

## 5. Current bottlenecks, quantified

**Prototype vs production.**  The F0-F18 gates are QEMU/simulation proofs on a
128 MiB guest (the dev host has 3.5 GiB RAM).  They prove the mechanism, not
a 4 PiB machine, a 1-4 TB appliance, or 4096 real cores; physical 1 GiB access
is now gated (`mem64_high_gate`), but >4 GiB is still HOST-only.  The G section of
`spec/MASTER_TASKLIST.md` is the production contract and intentionally keeps
those items open: real >4 GiB physical memory, ECC/RAS/hotplug, 16 KiB stacks
at 4096 real cores, full 64-bit guest effective addresses, product-resident
block cache, AVX-512/AMX, and GPU/IOMMU.  Do not cite an F gate as a
production hardware claim.

| Bottleneck | Why it blocks frontier capability | Evidence |
| --- | --- | --- |
| Quant formats | real GGUFs are Q4_K/Q6_K, not only Q4_0/Q8_0 | `ngguf.nas` supports F32/F16/Q4_0/Q5_0/Q5_1/Q8_0/BF16; Q4_K and Q6_K dequant/dot/GEMV/GGUF paths gated (`nq4k_gate`, `nq4k_dot_gate`, `nq6k_gate`, `nq6k_dot_gate`, `ngguf_q4k_gate`, `ngguf_q6k_gate`); all 32/256-weight dots inline unrolled in native NaN |
| Attention | `nmod_attn`, the per-token Q/K/V sublayer and two-Q/one-KV, 3-Q/1-KV, multi-token 3-Q/1-KV, real-shape 9 Q/3 KV one/two-token, a GQA+MLP layer, a 2-layer GQA stack and the real SmolLM2 30-layer 9/3 forward are gated; multi-token KV decode is still open | `nmod_attn_gate` |
| Model stack | the full 30-layer SmolLM2-135M forward runs natively from the raw GGUF through tied logits (`nmod_smol_forward_gate`, 1.45 G steps/token); multi-block rows and shape-derived bpr/rows gated (`nq_gemv_n`, `nq_gemv_n_256_gate`, `ngguf_shape_gate`) | `nmodel_gate` |
| Network | no TCP/IP/HTTP/serving surface | no `src/lib` network stack |
| Throughput | guest dispatch dominates; product cache is build-time only | `spec/BLOCK_CACHE.md`, `spec/FRONTIER_PERF.md` |
| Storage | no model store / streaming path | `nnvme_gate` has 64-bit LBA/extent/queue primitives; `ata_high_lba_gate` reads a sector at byte 4,352,000,000 through the one-sector ATA window, so >4 GiB addressing works without mapping; a store with extents/eviction is still open |
| Trust | OTS seed is public; no TPM/attestation | `nmanifest_gate`, `ots_gate` |

## 6. Claim policy

A frontier claim is allowed only with:

1. a public model and pinned weights;
2. a named host (CPU, RAM, storage) and the exact command;
3. an exact token/logit equality gate against an independent reference;
4. measured tokens/s, TTFT, TPOT and memory;
5. a reproducible build or signed image digest.

Until then, `spec/FRONTIER_AI_OS.md`'s non-claims stand.  The fastest way to
lose credibility is to add another horizontal prototype while no public model
runs end to end.

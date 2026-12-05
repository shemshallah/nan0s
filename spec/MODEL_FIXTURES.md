# Model fixtures for `nmodel_real_gate`

Status: probe result, 2026-12-04.  The purpose is to pin one public model and
its exact tensor mix so the native runtime work is driven by a real file, not
a synthetic shape.

## Fixture 1: SmolLM2-135M-Instruct Q4_0

Source (public, Apache-2.0):
`bartowski/SmolLM2-135M-Instruct-GGUF`,
file `SmolLM2-135M-Instruct-Q4_0.gguf`, 91,893,088 bytes.

GGUF header probe (first 8 MiB, tensor-info section included):

```
version 3
tensors 272
kv 37
general.architecture       llama
general.file_type          2 (mostly Q4_0)
llama.block_count          30
llama.attention.head_count 9
llama.attention.head_count_kv 3      -> 3:1 GQA
llama.embedding_length     576
llama.feed_forward_length  1536
llama.context_length       8192
llama.rope.dimension_count 64
llama.rope.freq_base       100000.0
llama.vocab_size           49152
tokenizer.ggml.model       gpt2
tokenizer.ggml.pre         smollm
```

Tensor type census:

| Type | Count | Notes |
| --- | ---: | --- |
| Q4_0 | 207 | attention/FFN matrices |
| F32 | 61 | norms and biases |
| Q8_0 | 1 | `token_embd.weight` [576, 49152] |
| Q4_1 | 3 | `blk.*.ffn_down.weight` [1536, 576] |

Representative tensors:

```
token_embd.weight      [576, 49152]  Q8_0
blk.0.attn_norm.weight [576]         F32
blk.0.ffn_down.weight  [1536, 576]   Q4_1
blk.0.ffn_gate.weight  [576, 1536]   Q4_0
blk.0.ffn_up.weight    [576, 1536]   Q4_0
blk.0.ffn_norm.weight  [576]         F32
blk.0.attn_k.weight    [576, 192]    Q4_0
blk.0.attn_output.weight [576, 576]  Q4_0
```

## What this means for the runtime

The current native stack already has:

- GGUF v3 parser and 64-bit tensor views (`ngguf`).
- Q4_0, Q5_0/Q5_1, Q8_0 and BF16 views/conversion (`nq4`, `ngguf_scale_gate`).
- One-head attention at dim 32/64 (`nattn`).
- Byte BPE tokenizer (`ntok`).
- Greedy/top-k sampling (`nmodel`).

Missing for this one model:

1. **Mixed-type dispatch.**  The FFN down projection is Q4_1 in this
   supposedly "Q4_0" file.  Multi-token causal attention a per-token Q/K/V attention sublayer and two-Q/one-KV, 3-Q/1-KV, multi-token 3-Q/1-KV, real-shape 9-Q/3-KV one/two-token GQA and a GQA+MLP layer are gated (`nmod_attn_gate`, `nmod_attn_layer_gate`, `nmod_gqa2_gate`, `nmod_gqa_gate`, `nmod_gqa_mt_gate`, `nmod_gqa_9_3_gate`, `nmod_gqa_9_3_mt_gate`, `nmod_layer_gqa_gate`).  Layer primitives add/scale/SiLU/SwiGLU are gated (`nmodel_layer_gate`), a first single-token/one-head composed layer is gated (`nmod_layer1_gate`), a two-token attention+MLP layer is gated (`nmod_layer_mt_gate`), and the same layer runs entirely over parsed GGUF tensor records (`nmod_layer1_gguf_gate`).  Q4_K now has the same path (parse -> 36-word copy -> dot/GEMV -> nmod dispatch; `ngguf_q4k_gate`).  Q6_K dequantization, dot/GEMV, GGUF dtype 14 and nmod dispatch are gated (`nq6k_gate`, `nq6k_dot_gate`, `ngguf_q6k_gate`); full-model wiring is still open.  Q4_1 dequant/dot/GEMV, single-tensor GGUF
   conversion, the per-tensor plan and the `nmod_gemv_gguf` dispatch
   (Q4_0/Q4_1/Q8_0) are gated (`nq4_1_gate`, `nq4_1_dot_gate`,
   `ngguf_q4_1_gate`, `ngguf_plan_gate`, `ngguf_scale_gate`); walking the
   full 272-tensor file is still open.
2. **GQA.**  9 Q heads and 3 KV heads, head dim 64; `nattn` is one head.
3. **30-layer loop.**  `nmod_forward` is a single embedding-average,
   RMSNorm and one projection; no residual, RoPE-per-layer, SwiGLU or
   per-layer KV.
4. **Q8_0 token embedding.**  The view and `nq8` dot exist, but the model
   loader must dispatch per-tensor type instead of assuming one projection.
5. **Tokenizer/chat template.**  Byte BPE exists; the SmolLM2 chat template,
   special tokens and stop sequences are not wired.
6. **Multi-block rows.**  dim 576/1536 means 18/48 32-weight blocks (or 3/6 Q4_K super-blocks) per row; `nq_gemv_n` handles this (32-weight and 256-weight blocks, `nq_gemv_n_256_gate`) and `nmod_gemv_gguf_tensor` derives bpr/rows from the GGUF shape.
7. **Capacity.**  The 272-tensor table and 91.9 MB image need a guest memory
   window above the small test fixtures; a 512 MiB QEMU run is the first
   target, then a file-backed 64-bit view.

## Gate order

1. `nq4_1_dot_gate` — Q4_1 loader conversion + dot/GEMV against the scalar reference (`nq4_1_gate` already covers dequant).
2. `ngguf_mixed_gate` — one GGUF with Q4_0/Q4_1/Q8_0/F32 tensors; per-tensor
   dispatch, no type confusion.
3. `nattn_gqa_gate` — two-head then 9/3 GQA attention, head dim 64.
4. `nmodel_layer_gate` — residual + RMSNorm + SwiGLU over real tensor views.
5. `nmodel_real_gate` — 30-layer SmolLM2-135M forward; greedy token ids must
   match a pinned llama.cpp transcript for a fixed prompt.
6. `nbench_gate` — named-host tokens/s, TTFT, memory.

Do not mark `nmodel_real_gate` done from a synthetic 1-layer token step.

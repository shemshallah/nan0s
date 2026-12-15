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

## First real run (2026-12-05)

Done in native NaN:

1. **Mixed-type dispatch.** Q4_0/Q4_1/Q8_0/F32 records dispatch by dtype;
   the 272-tensor plan converts every quantized tensor once.  Gated by
   `nmod_smol_load_gate` (ATA 179,479 sectors -> GGUF -> 30 layers).
2. **GQA.** 9 Q / 3 KV, head 64; real SmolLM2 30-layer 9/3 forward runs
   (`nmod_smol_forward_gate`).  The n=1 Wo source bug was found and fixed,
   and the 9/3 gate now uses a distinct concat buffer.
3. **30-layer loop.** Embedding -> 30 x (RMSNorm/GQA/Wo/residual,
   RMSNorm/SwiGLU/down/residual) -> final norm -> tied Q8 logits.
   Token 1 at position 0 -> 260, matching the C oracle; all 30 layer
   residuals compare bit-for-bit (`nmod_smol_layers_test.nas`).
4. **Q8 token embedding.** Q8 row dequant and the 49,152-row tied logits
   GEMV are native.
5. **Multi-block rows.** 18 blocks/row for 576, 48 for 1536; `nq_gemv_n`.
6. **Capacity.** Native 256 MiB layout: staging 0x04000000, converted arena
   0x09800000, workspace 0x0FC00000.  The staging area deliberately avoids
   the CLI clock block at 0x03EFF010, and the disk is padded to a 512-byte
   sector multiple.

Measured: load 1.172 G steps; forward 1.452 G steps (10.79 steps/weight);
2.624 G total, 0.04-0.06 tok/s on this Android host.  Cross-ISA estimates
are in `spec/agents/nmod_smol.md`.

Still missing for a text prompt and multi-token decode:

- **Real tokenizer.** The GGUF carries 49,152 GPT-2 tokens and 48,900
  merges; `ntok` is still a 24-merge toy.
- **RoPE and KV cache.** Position 0 is identity-RoPE and one-key attention;
  t>1 needs the rotary tables, causal mask, and a KV cache.
- **Chat template / stop tokens.**
- **Pinned llama.cpp transcript** for a multi-token prompt.

## Gate order

1. `nq4_1_dot_gate` — done.
2. `ngguf_mixed_gate` — done for the SmolLM2 mix.
3. `nattn_gqa_gate` — done through 9/3 and the real 30-layer model.
4. `nmodel_layer_gate` — done.
5. `nmodel_real_gate` — first token done (oracle match, bit-exact layers);
   the multi-token transcript is still the acceptance gate.
6. `nbench_gate` — first NaN numbers recorded; native-host comparison is an
   estimate, not a measurement.

Do not mark `nmodel_real_gate` done from a synthetic 1-layer token step.

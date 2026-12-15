# Universal model hosting roadmap

Status date: 2026-12-07. Target: any GGUF/safetensors model that fits,
loaded from disk, hosted by nanix, with a correct scalar fallback and
optional native kernels.

## Current anchor

- SmolLM2-135M-Instruct Q4_0 (mixed Q4_0/Q4_1/Q8_0/F32), 135M params.
- Native A64 core answers `The capital of France is Paris`.
- Portable `nan_cli` runs the ATA load, tokenizer, and scalar path; the
  C VM now supports `CODELEN`/`EXECN`.
- Portable scalar values now match the f32 oracle exactly: layer-0
  hidden state and q/kt/vt/context are bit-exact, single-token top-1 is
  260.  The portable scalar blocker is cleared.
- Portable ChatML text now produces `The capital of France is Paris`
  (about 13 minutes on this Android host with the scalar interpreter; the
  native EXECN benchmark is 5-7 s).
- nanix is pure NaN and belongs in the universal 64-bit image; it is not
  yet wired to the model or a model registry.

## Immediate next step: nanix wiring and metadata graph

1. Wire the nanix shell to the model (`smol` builtin or model job) so the
   portable image stops needing a dedicated test image.
2. Start the metadata-driven graph (layers/shapes/heads/rope/eps/context)
   and a descriptor test that reads the GGUF architecture keys.
3. Then generalize the loader/plan and tokenizer/chat-template metadata.

The scalar fallback must stay green while the graph is generalized.

## The eight layers

### 1. Universal loader
- Done: generic GGUF header/metadata/tensor-table parser; zero-copy nkv
  views; Q4_0/Q4_1/Q5_0/Q5_1/Q8_0/Q4_K/Q6_K/BF16/F32/F16 parsing.
- Partial: ATA staging and arena conversion; split files; mmap/lazy load.
- Missing: metadata-driven model plan; arbitrary tensor counts; arbitrary
  quant mix for the forward path; safetensors; sharded GGUFs.
- Hardcoded today: 272 records, 30 layers, SmolLM2 tensor names, arena
  layout, 107,606,016-byte arena, 256-position context.

### 2. Universal tokenizer
- Done: GGUF BPE vocab/merges, GPT-2 byte map, special `<...>` tokens,
  detokenizer, ASCII + UTF-8 tolerance.
- Partial: chat template is hardcoded ChatML for the demo.
- Missing: SentencePiece/WordPiece, metadata chat-template rendering,
  stop strings, streaming detokenization, per-model special-token policy.
- Hardcoded today: SmolLM2 ChatML, 49,152-token table size, 48,900 merges.

### 3. Universal compute graph
- Done: RMSNorm, GQA, RoPE, SwiGLU, residual, tied logits for one model.
- Partial: generic GEMV rows/chunks/dim; attention generic over n_keys.
- Missing: graph built from metadata (layers, hidden, heads, KV heads,
  head dim, FF, vocab, context, rope theta/scaling, eps); MHA/MQA/MLA;
  sliding window; LayerNorm; GELU/ReLU/ungated MLP; ALiBi/learned/none;
  untied embeddings.
- Hardcoded today: 30 layers, 576 hidden, 1536 FF, 9 Q / 3 KV, head 64,
  49,152 vocab, RoPE theta 100000, 256 positions, tied embeddings.

### 4. Portable fast kernels
- Done: A64 Q4_0/Q4_1/Q8_0 GEMV, fused attention, RMSNorm/SwiGLU/add;
  scalar fallbacks; `CODELEN`/`EXECN` in the A64 core and C VM.
- Partial: generic chunk/row shapes; the SmolLM2 scalar fallback now
  matches the f32 oracle bit-for-bit, but other quant types still need
  their own parity vectors.
- Missing: Q4_K/Q6_K native kernels; Q x F32/Q x Q/F16 x F16 matmul;
  sliding-window attention; KV-head-parameterized attention; cache
  blocking; a guaranteed-correct scalar path for every quant type.
- Rule: universal means correct first, fast second.

### 5. KV cache and memory manager
- Done: fixed 256-position f32 K/V cache, per-layer/per-head stride.
- Missing: context from metadata; paged/block KV; sliding-window eviction;
  arena sizing from model metadata; batch>1; model unload/reload.
- Today: ~200 MB for 135M; 0.6B-1B needs 1-3 GB and paging.

### 6. Sampler
- Done: greedy, xorshift32, temperature/top-k (`nmod_sample`).
- Missing: top-p/min-p, repetition penalty, typical sampling, stop
  strings/tokens from metadata, streaming tokens, Ctrl-C.
- Small code, large usability impact.

### 7. OS-level hosting (nanix)
- Done: nanix shell is pure NaN and in the universal image; ATA loader;
  file commands; terminal.
- Partial: `smol_load`/tokenizer/model driver exist as test images.
- Missing: `smol` builtin or model job; model registry (list/load/unload/
  switch); disk-backed model cartridges; permissions/isolation; streaming
  output; prompt history; model switch without reboot.
- S1 runner lacks `--disk`; nanix must run on a VM with the ATA backend.

### 8. Verification layer
- Done: forward/seq/dec/gen/text/load/tokenizer/encoder/prompt gates;
  Q4_0/Q4_1/Q8_0 oracles with native lane order; attention/element host
  checks; 256/256 byte map.
- Missing: arbitrary-metadata bounds fuzzing; dequant spec vectors for all
  quant types; random small matmul/attention reference tests; arena
  out-of-bounds checks for hostile files; Qwen3 cross-check.

## Minimal universal milestone

1. Load Qwen3-0.6B GGUF with a different path, zero code changes.
2. Load a 1B model with a different quant (e.g. Q4_K_M) and arch.
3. Tokenizer + chat template from the file.
4. Same kernels handle both; scalar fallback handles the rest.
5. nanix switches models live.

## Recommended order

1. Scalar layer-0 parity (unblocks portable text).
2. Metadata-driven graph descriptor (layers/shapes/heads/rope/eps).
3. Loader/plan generalization + Q4_K/Q6_K/Q5 coverage.
4. Tokenizer/chat-template metadata.
5. nanix model job + registry + disk-backed models.
6. Sampler/stop/streaming.
7. KV paging/context metadata.
8. Verification fuzzing and Qwen3-0.6B gate.

## What is already done (summary)

- Generic GGUF parse and nkv views.
- Real SmolLM2 ATA load, 272 records, 30 layers, native arena.
- Native Q4_0/Q4_1/Q8_0 GEMV, fused attention, RMSNorm/SwiGLU/add.
- Tokenizer/detokenizer, BPE encoder, special tokens, UTF-8 tolerance.
- A64 native path answers Paris; screenshot in Downloads.
- C VM `CODELEN`/`EXECN`; scalar fallback bodies and legacy converter.
- Extensive gates and C oracles for the current model.

## What is still SmolLM2-specific

Tensor names/count, 30 layers, 576/1536, 9Q/3KV, 49,152 vocab, ChatML,
RoPE theta, 256 context, arena size/layout, Q4_0/Q4_1/Q8_0-only forward,
tied embeddings, 272-record plan.

Those are the concrete things to delete on the way to Qwen3-0.6B.

## Scalar layer-0 finding (2026-12-06)

Scalar `SMOL_X` after layer 0 vs the f32 oracle (`stop=1`, `stage=2`,
token 1):

- both dumps are 2304 bytes (576 f32)
- max abs diff 146.68; the first element already differs
- scalar values are roughly 3-4x the oracle
- divergence is inside layer 0, before the final norm/head

Next: compare one Q4_0/Q8_0 block's dequantized scale and payload between
the legacy converter + scalar dot and the oracle.  The 3-4x factor points
at the f16->f32 scale word or the legacy block word layout, not the
attention math.  Reproducer: `src/tests/smol_scalar_layer0_dump.nas` plus
`nmod_smol_seq_oracle ... 1 xo.bin 2`.

Historical: resolved by the arena-scratch and stack-frame fixes below;
the converter and dot were correct.

## Scalar MLP isolation (2026-12-06)

- GQA-only scalar `SMOL_X` vs oracle `stage=1`: max diff **0.40**
  (values 0.1-0.4), so attention/RMSNorm/RoPE are close.
- Full layer vs oracle `stage=2`: max diff **146.7**, so the error is
  introduced by the **MLP/SwiGLU** stage.
- Verified correct: C-VM `FEXP` (`expf`), Q4_1 dot formula
  (`d*nibble + m`), Q4_0 low/high nibble passes, Q8 sign extension,
  legacy converter scale/payload words.
- Next: dump the SwiGLU gate buffer after `nmod_swiglu` and compare to
  the oracle's gate (add a gate dump), then check the down-projection
  GEMV.  Reproducer: `src/tests/smol_scalar_gqa_dump.nas`.
  Historical: resolved below; the wrappers, not the gate math, were the
  fault.

## MLP gate comparison (2026-12-07)

- SwiGLU gate buffer vs oracle `stage=3`: max diff **2.54**, values in
  the same range (e.g. -0.55 vs -0.89).
- Full layer diff is **146.7**; the MLP linearly amplifies the small
  GQA-residual diff (0.40).
- So the MLP is not catastrophically wrong.  The primary fix is to drive
  the GQA residual to ~1e-5: compare ffn RMSNorm output and each Q/K/V
  GEMV against the oracle, then the attention context.
- Oracle `stage=3` now dumps the post-SwiGLU gate.
- Resolved 2026-12-07: the MLP, dots and converter were fine; the error
  came from arena scratch placement and a stack leak.  See the section
  below.

## Scalar parity fixed (2026-12-07)

Four defects caused the 0.40 GQA residual and the 146.7 full-layer error:

1. `SMOL_KTAB`, `SMOL_NATIVE`, `SMOL_ROPETAB` and `SMOL_MLPSAVE` sat
   inside the portable arena (which ends at 0x03D7E400).  The converted
   tensor bytes at 0x037A1000 were read as a "native kernels ready" flag,
   so `nmod_rmsnorm`/`nmod_add`/`nmod_swiglu` took the native path and
   executed uninitialised words.  The portable defaults now live at
   0x03E33000..0x03E42000 above the C-VM arena; `a64_smol_env.sh` overrides
   them back to 0x0378F800..0x037B0000 so the A64 512 MiB layout stays
   below its 0x03800000 word window.
2. `nmod_rmsnorm`, `nmod_add`, `nmod_swiglu` and `nmod_attn_1` pushed a
   wrapper frame and then jumped into a scalar body that pushed a second
   frame.  Only one pop happened, leaking one stack word per call.  After
   a few calls GQA returned to a stale address and re-ran the token with
   `t=2`, shifting every Q head by two.  The scalar bodies now share the
   wrapper's frame and return through its epilogue.
3. `N1_SCORES` (attention scores) and `smol_forward1`'s token save were
   also inside the portable arena.  Defaults are 0x03E39100 and
   0x03E39000; the A64 layout overrides them to 0x037A8000/0x037A9000.
4. The native fused attention kernel hardcodes its scratch base at
   0x037B0000, which is inside the portable arena.  `SMOL_ATTSC_MOVZ` now
   selects 0x03E40000 for portable builds and 0x037B0000 for the A64
   layout, so native attention is enabled on both.

Verified against the f32 oracle (token 1 and the 5-token prompt):

- stage=1 attention residual: max diff **0**
- stage=2 full layer-0 `SMOL_X`: max diff **0**
- stage=4 q, kt, vt, ctx: max diff **0**
- single-token scalar forward: top-1 **260** (`T00000104`)
- incremental prefill/decode prefixes: top-1 260, 282, 260, 28, 30
  (oracle exactly)
- portable `smol_shell_test`: `.e. Paris`, exactly the oracle greedy
  tokens 30, 85, 30, 7042 for the bare prompt
- portable ChatML text: `The capital of France is Paris` (178-byte
  prompt, 6 greedy tokens, 54.1G guest steps, 13m06 on this host)

Reproducer: `tools/smol_scalar_parity_gate.sh` (single token, layer 0,
stage-4 Q/K/V/context, and the incremental prefill prefixes).  Oracle
stage=4 layout is `[q 576][kt 192][vt 192][ctx 576]` f32.
Portable text: `src/tests/smol_portable_text_test.nas` plus
`tools/smol_portable_text_gate.sh`.

# RAW_NAN_PERF — closing the tok/s gap without C in the product

Status: Phase 1 microkernel landed (2026-12-05); Phases 2-4 are the path to
x86-class throughput.  The product rule is strict: model, kernels, tokenizer
and JIT logic are NaN.  The C `nan_cli` is a development/test harness, not the
product.  The product cores are the NaN-native `src/native/kan16*.xa*` sources;
the bottom bootstrap is assembly/ROM.

## Measured Phase 1: Q4xQ8 VDP4B4 dot

`src/lib/nq4v.nas` implements one 128-weight chunk:

- 4 Q4_0 16-byte payloads concatenated (64 bytes);
- 128 Q8 activations in the VDP4B4 a0/a1 layout;
- 4 per-block scale products;
- one `VDP4B4` (128 MACs), then 16 lane extracts scaled and summed.

`nq4v_dot_gate` is exact: all-ones weights x Q8 127, scale 1/127 -> 128.0.

Benchmark (100,000 dots = 12.8M MACs) on the dev harness:

```
10,300,008 guest steps
0.328 s wall
103 steps/dot
39M MAC/s including interpreter and the C vector handler
```

Extrapolated to SmolLM2's 134.5M weights (1.05M dots): **~3.4 s/token,
~0.29 tok/s** before loads/norms.  That is only ~5x the scalar 0.05 tok/s.
The bottleneck moved:

| cost per 128 weights | steps |
| --- | ---: |
| VLOAD x3 + VDP4B4 + call/prologue | ~35 |
| 16 x (VGET, CVTIF, FMUL, FADD) | ~64 |
| loop/bookkeeping | ~4 |

The per-lane f32 reduce dominates.  The next pure-NaN step is a row-level
kernel with a per-row Q8 weight/activation scale, `VDP4B`, lane accumulation
across blocks, and one reduce per row.  Target ~0.15-0.25 steps/weight,
**~0.7-1.2 tok/s**.  Still not parity.

## Why the pure-NaN ceiling is low on the C harness

- `nan_cli` is C; its VDP4B4 is a scalar C loop (~0.3 GMAC/s).
- The NaN ISA has no vector int32->f32 or horizontal-sum op, so scaling and
  reduction fall back to scalar guest steps.
- The guest word is 8 bytes with a 32-bit payload: model memory and cache
  traffic are 2x, and VLOAD gathers bytes through `nan_read_bytes`.
- Interpreter dispatch is ~5 steps per 128 MACs even with VDP4B4; a row loop
  must be unrolled or compiled.

These are exactly the things the product core/JIT must fix.

## Product architecture

```
NaN model + kernels              src/lib/*.nas
NaN JIT/code generator           src/translate/*.nas
NaN-native core                  src/native/kan16_a64.xa64 / kan16_x64_body.nas
assembly bootstrap / EXECN shim  src/native (low-level, not C)
physical CPU                     ARM / x86 / RISC-V
```

The repository already has:

- `src/native/kan16_a64.xa64` (695 lines): a bare-metal AArch64 NaN core.
- `src/translate/a64.nas`: A64 emitters for NOP/RET/BR/MOVZ/ADD/SVC.
- `src/translate/block.nas`: NaN block translator; x86 backend first.
- `src/translate/common.nas`: byte emitters.
- `src/native/kan16.xa` and `kan16_x64_body.nas`: the x86 core with the
  AVX2/SSE2 vector family and CODELEN/EXECN.

The A64 core now has the vector family (`VZERO`, `VBCAST`, `VLOAD`, `VSTORE`,
`VADD8`, `VSUB8`, `VADD32`, `VSUB32`, `VMUL32`, `VDP4B`, `VDP4B4`, `VGET`,
`VSET`) plus scalar FP (`FADD`, `FSUB`, `FMUL`, `FDIV`, `FSQRT`, `CVTIF`,
`CVTFI`).  `a64_vec_gate` runs the full 128-weight Q4xQ8 dot on the A64 core
under QEMU and proves 128.0.  The handlers are scalar A64 loops today; the
NEON lowering and JIT are the next step.

## Phase 2 — A64 vector core + NaN JIT

2a. **Done.** Vector family + scalar FP in `kan16_a64.xa64`; the full
    Q4xQ8 dot is exact on QEMU A64 (`a64_vec_gate`).  NEON lowering of the
    vector handlers remains for 2b.

2b. Extend `src/translate/a64.nas` with the encoders needed for a Q4xQ8
    GEMV row: `ldr/ldp q`, `stp`, `sdot`/`smull`+`sadalp`, `scvtf`, `fmul`,
    `fadd`, `addv`, `subs`, `b.ne`, `ret`, and the calling convention.
    Gate emitted words against `clang -c`/`llvm-objdump` reference hex.

2c. **Done.** `CODELEN`/`EXECN` in `kan16_a64.xa64`: copy XLEN bytes from
    the guest byte address, flush I-cache lines, call the native block.  The
    generated-code ABI is x19=guest memory, x21=guest regs; code may use
    x0-x18/x30 and must preserve x19-x27 and w20-w23.  `a64_jit_gate` proves
    both a raw data block and a block emitted by the NaN `a64.nas` encoder
    (movz/str/ret) write guest r1=42.

2d. **First native dot done.** `a64_gemv_gate` emits a 55-instruction
    NEON block from NaN (`a64_gemv.nas`): `movz`, eight `ldr q` act loads,
    nibble unpack, eight `sdot`, `addv`, `scvtf`, scale `fmul`, guest-reg
    store, `ret`.  EXECN runs it on A64 `max` and it returns exactly 128.0
    (220-byte block).  The packed test blob lives at 0x43D90000.
    Remaining: fill the packed arena from the real GGUF payloads, emit a
    full row loop, and wire the 30-layer model.

2e. Targets on this phone: **20-60 tok/s**; on x86 AVX2/VNNI: **150-300
    tok/s**; within ~1.5-2x of llama.cpp on the same host.

## Phase 3 — packed memory + multi-core

- A packed byte-addressed model window (no 8-byte word doubling), 512-bit
  loads, weights/activations in 1x layout.
- Q8/Q4 conversion once; scales separate; rows padded to 128-weight chunks.
- Split GEMV rows across APs; KV cache in packed memory.
- Target the phone memory floor: 90-140 MB/token at 20-50 GB/s.

## Phase 4 — full text decode

- Real GPT-2/SmolLM2 BPE (49,152 tokens, 48,900 merges).
- RoPE tables, causal attention over t>1, KV cache.
- Chat template/special tokens; pinned multi-token transcript.
- Quality gate for Q8 activations vs the exact f32 scalar path.

## x86 parity definition

Parity means matching native quant runtimes on the same model and host class,
not matching an arbitrary x86 desktop from a phone.  The targets are:

| host | native estimate | NaN target |
| --- | ---: | ---: |
| AArch64 phone | 20-60 tok/s | 20-60 tok/s |
| x86-64 AVX2/VNNI | 150-400 tok/s | 150-300 tok/s |
| RISC-V RVV | 3-30 tok/s | 3-30 tok/s |

If the product runtime is interpreted NaN, this is impossible; the JIT/A64
vector core is the only path.  The architecture's value is one portable NaN
image plus a small per-target JIT/core backend, with capability isolation and
determinism, at no worse than ~2x native quant throughput.

## Immediate next gate

1. ~~QEMU A64 boot of the native core with the Phase 1 dot image.~~ done.
2. ~~Vector-family handlers in `kan16_a64.xa64` pass the 128.0 gate.~~ done.
3. ~~A64 GEMV codegen emits a 128-weight dot; packed test blob first.~~ done.
4. ~~EXECN runs a native block; result matches the interpreted NaN kernel.~~ done.
5. ~~NEON encoders~~ done.
6. Dynamic packed arena from real GGUF payloads + row loop + model wiring.
7. NEON-lower the A64 vector handlers; measure on real hardware.

## Phase 2 progress: native A64 row GEMV (2026-12-05)

`src/translate/a64_mv.nas` emits a specialized NEON Q4xQ8 row GEMV for a
packed matrix.  The native layout is 80 bytes per 128 weights:

```
+0   4 x f32 Q4 block scales
+16  4 x 16-byte Q4 payloads (signed 4-bit nibbles)
```

Activation chunks are 144 bytes: 128 int8 Q8 values then 4 f32 Q8 block
scales.  The kernel zeroes four sdot accumulators per chunk, applies the
q4*q8 scale vector per block, accumulates rows in f32, and reduces with
`faddp` once per row.  `a64_mv_gate` proves two rows x two chunks with
distinct per-block scales (-156.0, 2336.0).

Instruction cost is ~51 A64 instructions per 128 weights per row, so a
full SmolLM2 token is ~54M native instructions before attention/norms.
This replaces the 10.8-guest-steps/weight scalar path.

## A64 model memory and transport

- Guest window widened to 64 Mi words (`w23=0x03FFFFFF`), 512 MiB QEMU RAM.
- Relocated 512 MiB layout in `tools/a64_smol_env.sh`: staging word
  0x00A00000, guest arena 0x02000000, plan 0x03780000.
- `tools/mk_smol_stage.py` interleaves a GGUF into the core's 32-bit
  payload slots for QEMU `-device loader`; `tools/a64_run.sh` takes
  `A64_MEM` and `A64_LOAD`.  `a64_mem_gate` proves the transport.
- `nmod_smol` now exposes `smol_prepare` after the ATA read loop, so a
  preloaded staging image can drive the same NaN parse/convert code.
- Measured: the interpreted 272-tensor conversion exceeds 6.5 minutes on
  QEMU.  The reference path stays available, but the fast path must use a
  prebuilt native arena and native Q8 activation quantization.

## Next kernels

1. `a64_q8_quant`: read f32 guest payloads, per-32 max/scale, round, write
   the native 144-byte activation chunks.
2. Native arena pack: GGUF Q4_0 -> 80-byte chunks, nibbles biased by XOR
   0x88, rows padded to 4-block chunks.
3. Plan-driven forward: emit one GEMV kernel per tensor at boot, keep the
   existing guest RMSNorm/GQA/SwiGLU, and add a native Q8 embedding/logits
   path for the tied Q8_0 matrix.
4. Tokenizer and KV/RoPE on the A64 core.

## Phase 2: native Q8 activation quantization

`src/translate/a64_q8.nas` emits a native quantizer for f32 activations in
the guest backing store.  Each 32-value block computes max(abs), d=max/127,
inv=127/max, rounds with `frintn`, and writes signed int8 values.  Chunks are
128 int8 acts followed by four f32 scales; padding blocks stay zero because
the buffer is cleared first.  `a64_q8_gate` checks 18 blocks (5 chunks) of
exact integer fixtures.

**MMU-off rule:** the A64 core runs with the MMU off, so native unaligned
loads/stores can fault.  Guest f32 payloads live at bits 16..47 of an aligned
8-byte word; native code must load the aligned word, shift right 16, and
`fmov` to an FP register.  Guest-word output stores must be aligned 8-byte
stores of `payload << 16`.  The quantizer and dump follow this rule; earlier
`ldur`/`stur` at +2 faulted only under QEMU.

## Phase 2: native Q8 GEMV (tied embedding / logits)

`a64_emit_q8mv` implements the Q8_0 matrix path used by token_embd and the
tied logits: 144-byte chunks (16B f32 scales + four 32B int8 payloads) times
144-byte activation chunks, four sdot accumulators, per-block scale products,
and one `faddp` reduce per row.  `a64_q8mv_gate` runs the first 64 rows of
the real Q8_0 token_embd tensor (576 columns, 5 chunks) and matches the
independent reference exactly.

Native model kernels now cover Q4_0 GEMV, Q8_0 GEMV, and Q8 activation
quantization.  Remaining for a full A64 token: build the full arena
(Q4_0/Q8_0/F32, Q4_1 fallback), emit one kernel per plan tensor at boot,
wire nmod_smol's RMSNorm/GQA/SwiGLU to the native calls, then the tokenizer.

## Full native arena (all quantized tensors)

`tools/mk_native_arena.py --all` packs every Q4_0 and Q8_0 tensor into the
105,615,360-byte native arena (70,225,920 Q4 + 35,389,440 Q8), with 4-block
row padding.  The three Q4_1 ffn_down tensors and 61 F32 norms go to a
4,262,400-byte guest-word fallback blob (Q4_1 blocks are 6 words: f32 d,
f32 m, four payload words; norms are f32 guest words).  The manifest records
each tensor's native offset or fallback guest word.  `native_arena_gate`
checks all 272 records, the 208 packed tensors, non-overlap, and the
fallback format.

512 MiB layout for the prebuilt path: arena at 0x50000000 (ends 0x564A0000),
fallback at 0x5A000000 (guest word 0x02C00000, ends 0x5A410E00).  No staging
or on-device conversion is needed for the fast forward.

### Next wiring

1. `mk_smol_plan.py`: manifest -> SMOL_PLAN table, norm pointers, Q4_1
   fallback pointers.
2. At boot emit one Q4/Q8 GEMV kernel and one Q8 quantizer per plan tensor;
   keep a (blocks, rows, chunks, code, len) dispatch table.
3. Route `nq_gemv_n` to the native dispatch; Q4_1 entries use the existing
   scalar kernel over the fallback blob.
4. Add a native Q8 row dequant for token_embd; reuse guest RMSNorm/GQA/
   SwiGLU and the existing first-token oracle (token 1 -> 260).
5. Tokenizer, KV/RoPE, multi-token loop, then the on-device NaN converter
   or a native ATA/GGUF path for the product boot.

## A64 full-model status (2026-12-05)

Two end-to-end gates now pass on the A64 core.

**Scalar/f32 path.** The full 30-layer model runs from the prebuilt guest
arena and produces `T00000104` (token 260), matching the C f32 oracle.  The
run is 2.62G guest steps, 6m48s under QEMU TCG (~6.4M steps/s).

The earlier wrong token (40197) came from a harness layout bug, not the
model: with `nmod_smol.nas` assembled at word 0x2000, the model's low scratch
(0x5400-0x56FF) overwrote live code.  The tests now place the library at
0x10000 and the plan/data above it, as the C harness does.  The core also
needed the 24-bit `CALLF` form (op 0x39), which it previously trapped.

**Native Q4_0/Q8_0 path.** The full 30-layer forward using the emitted
native GEMV/quantizer/dequant kernels produces `T0000001C` (token 28) in
**16s under QEMU TCG** (~25x faster than the scalar path).  This token is not
a f32 comparison: the native kernels quantize activations to Q8 per 32-value
block, exactly the llama.cpp Q4_0-Q8_0 scheme.  `nmod_smol_oracle.c` now has
a `SMOL_Q8=1` mode that emulates this; it produces the same token 28.  The
logits correlate 0.99981 with the f32 path; the top two are token 28
(13.2928) and token 260 (13.2768), a 0.016 margin, so the corner between
them is a quantization tie rather than a numerical fault.

Two wiring bugs were fixed while bringing this up:

- `smol_gqa_step` computed the native per-head stride (25,600 bytes) and
  then overwrote it with the scalar 5,760-word stride, so Q/K/V heads 1+
  read the wrong rows.
- `mk_smol_plan.py` only recognized the string `Q4_1`, while the packed
  manifest used numeric dtype 3; layers 0/1 `ffn_down` therefore got stride
  5 instead of 6 and a null dot pointer.  Both forms are accepted now.

Layer 0 on the native path matches the Q8 oracle to a few ULP after GQA and
after the MLP (`a64_smol_native_layer0_test.nas`).  The remaining product
gap is the tokenizer, RoPE/KV cache, and the multi-token loop; the single
token path is complete on both the f32 and native engines.

## Multi-token prefill (2026-12-05)

`smol_forward_n` prefills up to four tokens through the native kernels:
reverse-order embedding (SMOL_X aliases X+0), per-token RMSNorm and GQA,
RoPE on the head-major Q/K buffers (`nmod_rope` plus a 512-word cos/sin
table), causal attention over the window, and a per-token MLP.  Token 0 is
saved across the SMOL_X alias so the per-token copies cannot destroy it.

The sequence `[1,260,28,1000]` produces token 24 on both the A64 core and the
`SMOL_Q8=1` sequence oracle (`nmod_smol_seq_oracle.c`).  Layer-0 GQA and MLP
states match the Q8 oracle to a few ULP for all four tokens.  Four-token
prefill is 52s under QEMU TCG.

Remaining product work: a KV cache for incremental decode (the current path
recomputes the window), the real GPT-2/SmolLM byte-level BPE tokenizer from
GGUF metadata, sampling, and the chat loop.  The single-token and 4-token
numerical paths are complete and gated.

### Layout-independent dot selection

The relocated scalar plan bakes a guest address for the Q4_0 dot in
`plan[10]`.  Adding the multi-token code shifted `nq4_dot32` by two words,
so Q4_0 `ffn_down` layers 2+ called the wrong address and the full scalar
token drifted to 30337.  Q4_1 layers override the pointer, which is why
layer 0 stayed exact.  `smol_mlp_step` now selects the dot by stride
(`nq4_1_dot32` for stride 6, `nq4_dot32` otherwise) and ignores the baked
address.  The scalar full forward is back to token 260; native paths were
unaffected because the native Q4 kernel ignores the field and Q4_1 uses the
stride override.

## Incremental decode with KV cache (2026-12-06)

`nmod_attn_1` is a single-query attention primitive over a cached K/V span
(up to 256 keys, dim 64).  `smol_gqa_dec` projects one token, applies RoPE,
appends K/V to the per-layer cache, attends over positions 0..pos, then
runs Wo/residual; `smol_decode_step` adds the MLP and `smol_forward_dec`
drives the token-by-token loop.

Cache layout: K at guest word 0x00500000, V at 0x00668000, layer stride
0xC000 words, kv-head stride 0x4000 (256 positions x 64 dims, f32).  This
sits below the staging area and below the physical RAM end: guest words at
or above 0x03800000 map past the 512 MiB RAM window, so the earlier
high-address cache hung on the first V store.

The teacher-forced sequence `[1,260,28,1000]` decodes incrementally to token
24, matching the prefill path and the Q8 oracle; 51s under QEMU TCG (16s for
one token).  Next: greedy generation, then the BPE tokenizer.

## Greedy generation (2026-12-06)

`smol_generate` runs the incremental loop: embed, 30 decode layers at the
current position, final norm + tied Q8 logits, argmax, repeat.  From seed
token 1 the A64 core produces

    1, 28, 284, 260, 550, 827

which matches the `SMOL_Q8=1` sequence oracle exactly.  Six tokens take
77s under QEMU TCG (the cache makes each step independent of the prefix
length apart from the attention span).  This completes the numeric
generation loop; only text tokenization/detokenization remains before a
prompt-in/text-out demo.

## Native hardware benchmark (2026-12-06)

The 16s/token figure is QEMU TCG interpreting the A64 kernels, not the
product.  `tools/bench_native_gemv.sh` executes the exact emitted Q4/Q8
GEMV templates natively on the host CPU over the packed arena (dev-only C,
never the product path).  On this device (Cortex-A55 class, `asimddp`):

    full 211-tensor Q4/Q8/Q4_1 matmul workload: 16.7-19.1 ms/token
    (~52-60 tok/s; host frequency/thermal variance)

The native forward is **31.0M guest steps** (measured with a temporary core
counter), versus 2.62G for the scalar path.  At a plausible 100-200M
steps/s for the A64 interpreter, that is 0.16-0.31s of guest work plus the
28ms of matmul, i.e. roughly 3-6 tok/s end-to-end today.  The step count is
dominated by the two scalar Q4_1 `ffn_down` layers (~19M steps) and guest
attention/norm/SwiGLU.

Next performance work, in impact order:

1. Pack Q4_1 into the native arena and emit a native Q4_1 GEMV; this
   removes ~19M interpreted steps.
2. Fuse single-token attention + softmax into a native kernel.
3. Fuse RMSNorm/SwiGLU/residual where profitable.

With (1)+(2) the guest work should fall to a few million steps, putting the
native estimate in the 15-30 tok/s range.

## Native Q4_1 + fused attention (2026-12-06)

Both remaining performance items are implemented and gated.

### Q4_1 x Q8_0 GEMV
- `src/translate/a64_q41.s/.nas`: 114-word kernel, 96-byte native chunk
  (4 f32 d, 4 f32 m, 4x16B payload), unsigned 0..15 nibbles, `sdot` with
  ones for the activation sum, a separate scalar m accumulator, and a
  per-row `v24` reset (the first row of the first call previously
  accumulated the previous kernel's `v24`).
- `nq_ktab_init` emits Q4/Q8/quant/deq/Q4_1/attention from one reusable
  table; `nq_gemv_n` routes native stride 6 to KTAB+8/9.
- The Q4_1 oracle now follows the kernel's four-lane accumulation order.
  The sequence/decode reference token moves 24 -> 44.

### Fused attention + softmax
- `src/translate/a64_attn.s/.nas`: generic over `n_keys` (<=256) and
  `dim` (multiple of 4), guest-word f32 Q/K/V, max-subtracted softmax with
  a degree-5 `2^f` polynomial, four-lane `fmla` dot and context
  accumulation, packed-f32 scratch at `SMOL_ATTSC` (0x037B0000).
- KTAB+12/13; `nmod_attn_1` is now a thin `EXECN` wrapper.
- Host check against a C softmax reference: max abs error 5.5e-7.

### Gates (QEMU TCG)
- forward: token 28
- 4-token prefill: token 44
- incremental decode: token 24
- greedy generation: 1, 28, 284, 260, 550, 827
- wall: forward 10s, prefill 26s, decode 29s, generation 43s (6 tokens)

The sequence/decode token difference is the incremental KV path plus the
fused attention's f32 order; the greedy generation sequence is unchanged.

Remaining: tokenizer/detokenization for the prompt-in/text-out demo and a
host end-to-end timing pass.

## Native element kernels (2026-12-06)

RMSNorm, SwiGLU, and residual add are now native A64 kernels emitted from
the same reusable KTAB (slots 14..19).  The NaN bodies are thin `EXECN`
wrappers.

- RMSNorm: four-lane sum of squares, scalar `fsqrt`/`fdiv`, four-lane
  scale.  Host check vs the same four-lane reference: 2.4e-7.
- SwiGLU: four-lane `exp(-g)` with the degree-5 `2^f` polynomial.
  Host check: 6.0e-7.
- Residual add: exact.
- Reproducible: `tools/attn_check.sh`, `tools/elem_check.sh`.

The host matmul benchmark now includes native Q4_1 and the 107,606,016-byte
arena: 211 tensors, **16.7-19.1 ms/token (~52-60 tok/s matmul-only)**.

Gates after the element fusion:

- forward: token 28
- 4-token prefill: token 24
- incremental decode: token 24
- greedy generation: 1, 28, 284, 260, 550, 827
- wall: forward 11s, prefill 28s, decode 27s, generation 40s (QEMU TCG)

The prefill and decode now agree at 24; the native element order is the
reference.  The generation sequence is unchanged.

## Tokenizer (2026-12-06)

The product detokenizer is native and reads the GGUF vocab directly:

- `ngguf_parse` intercepts `tokenizer.ggml.tokens` and
  `tokenizer.ggml.merges` during the existing metadata scan and records
  their storage offsets/counts.
- `smol_tok_init` builds a 49,153-entry string-offset table at
  `SMOL_TOKTAB` (default `0x03D80000`, directly above the arena; the A64
  test layout uses `0x037B0800`).
- `ntok_detok` walks a token string, decodes UTF-8, and reverses the GPT-2
  byte-to-unicode map to emit the original bytes on `PUTC`.
- `smol_prepare` builds the table once after parsing; `smol_load` jumps
  explicitly to `smol_prepare` instead of falling through into
  `smol_parse`.

Reproducible gates:

- `tools/a64_ntok_map_gate.sh`: all 256 GPT-2 byte mappings (256/256).
- `tools/a64_smol_tok_gate.sh`: GGUF parse + detokenizer, 27 s.
- `tools/a64_smol_text_gate.sh`: native generation + detokenizer,
  `<|im_start|>, and the other two`, 61 s.
- `tools/nmod_smol_load_gate.sh`: full ATA -> GGUF -> tokenizer table ->
  converted plan, 1.197G guest steps, 20 s.

The remaining tokenizer work is the text encoder: the SmolLM GPT-2
pre-tokenizer plus the 48,900 merge ranks, both in NaN.

## BPE encoder (2026-12-06)

The encoder is native and shares the GGUF vocab/merge arrays:

- `ntok_vocab_init` builds a 65,536-slot FNV-1a vocab string -> id hash.
- `ntok_merge_init` walks the 48,900 merges and stores
  `(idA,idB,idAB)` triples in `SMOL_MERGELIST`.
- `ntok_byte_init` maps all 256 raw bytes through the GPT-2
  byte-to-unicode table to single-byte token ids.
- `ntok_bpe` applies the lowest-rank adjacent merge, using the merge list.
- `ntok_encode` implements the ASCII GPT-2/SmolLM pre-tokenizer
  (contractions, letters, digits, punctuation, whitespace) and emits ids.
- `smol_generate_prompt` prefills an arbitrary prompt with the KV cache and
  then decodes the continuation.

`smol_prepare` now builds the vocab, merge, and byte tables after the
detokenizer table.

Gates:

- `tools/a64_ntok_enc_gate.sh`: vocab ids, merge ranks, all 256 byte
  mappings, BPE for hello/world/ the/Hello/, and full-string encodings.
- `tools/a64_smol_text_gate.sh`: encodes `The capital of France is`,
  prefills, generates six tokens, and detokenizes (86 s).
- `tools/nmod_smol_load_gate.sh`: full ATA load + encoder tables,
  1.403G guest steps, 24 s.

Limitations: the pre-tokenizer is ASCII; Unicode `\p{L}`/`\p{N}` classes
are not implemented yet. Chat special tokens must be supplied as ids
because the literal `<|im_start|>` text is BPE'd as ordinary punctuation.

## Special tokens and chat prompt (2026-12-06)

`ntok_special_init` collects vocab tokens whose strings look like `<...>`
into `SMOL_SPECIAL` (id, storage offset, length).  `ntok_encode` checks
that table before the pre-tokenizer, so literal `<|im_start|>`,
`<|im_end|>`, and `<|endoftext|>` become their single vocab ids instead
of being BPE'd as punctuation.

The text demo now encodes a full chat prompt:

```
<|im_start|>system
You are a helpful AI assistant named SmolLM, trained by Hugging Face<|im_end|>
<|im_start|>user
Hello<|im_end|>
<|im_start|>assistant
```

The encoded prompt starts with id 1 and prefills/generates through the
native KV cache.  On this quantized 135M checkpoint the continuation is
`-` followed by EOS tokens; the tokenizer/model/text path is deterministic.

The SmolLM plan/data regions moved to `0x1A000`/`0x1E000`/`0x1E300` so
the image stays under the A64 core's 128K-word guest copy limit.

Gates after the change:

- text: PASS, 110 s
- full ATA loader: 1.407G guest steps, 25 s

## Prompt prefill fix (2026-12-06)

`smol_prefill_token` was calling `smol_decode_step` without putting the
layer index in `r1`, so every layer ran as layer 0.  `smol_generate_prompt`
also kept its prefill/generation indices in `r5`, which the decode path
clobbers.  Both are fixed; the 4-token prompt `1,260,28,1000` now matches
the seq oracle (token 24) through both `smol_forward_dec` and
`smol_generate_prompt`.

The factual prompt `The capital of France is` now continues with
`.e. Paris is,` (6 greedy tokens).  Gates:

- `tools/a64_smol_prompt_gate.sh`: prompt prefill = seq oracle.
- `tools/a64_smol_text_gate.sh`: factual continuation, 145 s.

## Unicode-tolerant pre-tokenizer (2026-12-06)

`ntok_is_letter` now treats every byte >= 0x80 as a letter, so contiguous
UTF-8 sequences group with adjacent ASCII letters instead of being split
as punctuation.  Validated against the reference BPE:

- `café` -> `[83, 1939, 2756]`
- `你好` -> `[18645, 250, 48392, 138]`
- `naïve`, `Привет`, `こんにちは` also match.

This is not full `\p{L}`/`\p{N}` Unicode property support: non-ASCII
digits and punctuation are grouped as letters.  It is a deliberate
tolerance layer until compact Unicode tables are added.

## RoPE table fix (2026-12-06)

The test RoPE fixture only covered positions 0..7.  `nmod_rope` indexes
`tab[(pos*32 + i)*2]`, so every token after position 7 read past the
table into unrelated memory.  This corrupted all prompts longer than
eight positions and was the root cause of the degenerate chat output.

- `.a64_rope256.nas`: 256 positions x 32 pairs (theta=100000),
  16,384 words.
- SmolLM tests copy the full table; the A64 core guest copy limit was
  raised from 128K to 256K words.
- Chat prompt now answers coherently: `Hello. I'm a helpful`.
- Factual prompt: `.e. Paris.`.

Gates: text 291 s, prompt, seq, dec, and gen all pass.

## Multi-token parity (2026-12-06)

The Q8 oracle's Q4_0 path used a scalar per-block integer dot, while the
native Q4_0 GEMV uses four `sdot` lanes and a horizontal
`(lane0+lane1)+(lane2+lane3)` reduction.  The oracle now mirrors the
native lane order.  For `1,260,28,1000` both the oracle and the native
path return token 24; the seq gate builds and runs the oracle and asserts
that reference before running the native path.

Single-token references remain Q8 -> 28, f32 -> 260.

## Paris chat answer (2026-12-06)

With the 256-position RoPE table and the corrected special-token bounds,
the full system+user chat prompt

```
<|im_start|>system
You are a helpful AI assistant named SmolLM, trained by Hugging Face<|im_end|>
<|im_start|>user
What is the capital of France?<|im_end|>
<|im_start|>assistant
```

answers:

```
The capital of France is Paris
```

in six greedy tokens.  The text gate asserts that exact string (294 s).

## Portable scalar fallback (2026-12-06)

`SMOL_NATIVE` now selects the element/attention path at runtime.  A64
tests call `nq_ktab_init`, which sets native mode; portable builds emit
with `SMOL_NATIVE_OK=0` and run the old NaN RMSNorm/SwiGLU/add/attention
bodies instead of `EXECN`.  The A64 gates are unchanged (seq 24, text
`The capital of France is Paris`).

`src/tests/smol_shell_test.nas` loads the GGUF through ATA, copies the
256-position RoPE table, prints a nanix-style prompt, and runs the
portable scalar path.  The load/encoder/generation path executes, but the
portable scalar model currently emits EOS instead of the answer; the
native A64 path remains the working demo.  Next step is comparing the
scalar vs native hidden states to locate the numerical/layout difference.

## Portable scalar layout blocker (2026-12-06)

The portable scalar path now runs (the `smol_forward1` stack/link collision
is fixed), but its logits are wrong: token 36482 instead of native 28 /
f32 260.  Root cause: `smol_prepare` packs the arena in the A64-native
layout (80-byte Q4_0, 96-byte Q4_1, 144-byte Q8_0 chunks), while the
scalar `nq4_dot32` / `nq4_1_dot32` / `nq8_dot32` still expect the legacy
GGUF block layout (18/20/34 bytes per 32 weights).  The scalar stages
return success but consume misaligned weights.

Fix options: (1) scalar packing mode in `smol_prepare` for
`SMOL_NATIVE_OK=0`, using the legacy blocks and dots; (2) new scalar dots
that consume the native 80/96/144-byte chunks; or (3) implement
`CODELEN`/`EXECN` in the portable C VM so it can run the native kernels.
The native A64 path remains correct: `The capital of France is Paris`.

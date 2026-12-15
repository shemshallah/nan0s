# nmod_smol — native SmolLM2-135M Q4_0 loader + first-token forward

Status: first real model run complete and gated (2026-12-05).

This is the first end-to-end SmolLM2-135M-Instruct Q4_0 token executed with
every model component in native NaN.  The only C is the independent test
oracle and the VM/CLI platform.

## Files

- `src/lib/nmod_smol.nas` — product path: ATA load, GGUF walk, per-tensor
  conversion plan, Q8 embedding row, 30 GQA+SwiGLU layers, final RMSNorm,
  tied Q8 logits, argmax.
- `src/lib/nmod_gqa.nas` — fixed the n=1 Wo source (see below).
- `src/tests/nmod_smol_load_test.nas` — load/convert gate.
- `src/tests/nmod_smol_forward_test.nas` — full first-token gate.
- `src/tests/nmod_smol_stage_test.nas` — embed / GQA / one-layer differential.
- `src/tests/nmod_smol_layers_test.nas` — 30-layer residual dump.
- `src/tests/nmod_smol_oracle.c` — CPU reference (test-only).
- `tools/nmod_smol_load_gate.sh`, `tools/nmod_smol_forward_gate.sh`.

## Fixture

`SmolLM2-135M-Instruct-Q4_0.gguf` from
`bartowski/SmolLM2-135M-Instruct-GGUF`, 91,893,088 bytes,
sha256 `bcc3af2849ad6095af57e9b5cd43775256efdc66e306acb529172f92d0c04b03`.
272 tensors, 30 layers, 576/64, 9 Q / 3 KV, FF 1536, vocab 49152, GPT-2 BPE.
Tensor mix: 207 Q4_0, 61 F32 norms, 3 Q4_1, 1 Q8_0 embedding.

The disk is the raw GGUF padded to 91,893,248 bytes (512-byte sector
multiple).  The payload bytes are unchanged; padding only avoids the ATA
device's zero-fill of a partial final sector.

## Native load

`smol_load` reads 179,479 sectors with `ata_read28`, parses GGUF with
`ngguf`, walks all 272 records, validates the fixture shapes, and converts
every quantized tensor once into a word-aligned arena:

```
staging   0x01000000..  (byte 0x04000000, 91,893,248 B)
arena     0x02600000..0x03D7E400  (byte 0x09800000, 98,537,472 B)
workspace 0x03F00000..  (byte 0x0FC00000)
```

`tools/nmod_smol_load_gate.sh`:

```
PASS (ATA 179479 sectors, GGUF 272 records, 30 layers, native conversion)
1,172,174,486 guest steps, ~21 s on the Android host
```

The staging/workspace addresses deliberately avoid the CLI clock block at
byte `0x03EFF010` (it overwrites 12 bytes every 100k steps).

## Native first token

Token id 1 at position 0.  Position 0 makes RoPE the identity and makes the
one-key attention context exactly V, so this is a full 30-layer forward
without a KV cache:

```
embedding row (Q8) -> 30 x [RMSNorm, GQA 9/3, Wo, residual,
                            RMSNorm, gate/up SwiGLU, down, residual]
-> final RMSNorm -> tied Q8 logits (49152 rows) -> argmax
```

```
nmod_smol_forward: PASS (30 layers, token 1 at pos 0 -> 260, oracle agrees)
2,623,681,836 guest steps (load + forward), 37 s wall in the gated run
forward only: 1,451,507,350 guest steps
```

Verification:

- embedding row: bit-exact vs the oracle;
- V, context and Wo output: bit-exact;
- all 30 layer residual vectors: **bit-exact** (max diff 0.0);
- first-token id 260 matches the independent C oracle;
- the C oracle's top-5 is 260/28/30/253/216 (margin 0.02 over token 28), so
  the exact-id match is a meaningful check.

## Bugs found by the real model

1. `nmod_gqa` used the concat buffer for the n=1 Wo source while the gate
   aliased concat to ctxbuf.  n=1 now uses the stored ctxbuf pointer; the
   9/3 gate uses a distinct concat buffer.
2. The loader advanced 256 words per ATA sector while `ata_read28` packs a
   512-byte sector into 128 words.
3. Layer classification treated every 18-byte name as `output_norm.weight`;
   `attn_k.weight` is 19 bytes and `attn_q/k/v` suffixes are 13 bytes.
4. The classify kind dispatch clobbered the parsed layer in `r2`.
5. The down stride was stored at `entry+slot+9` instead of `entry+9`.
6. Staging overlapped the CLI clock block at `0x03EFF010`.

## Benchmark (this Android host)

Exact guest steps are stable; wall time varies with host load (37-44 s total
observed).  The interpreter runs at roughly 60-90 M guest steps/s.

| phase | guest steps | wall estimate |
| --- | ---: | ---: |
| native load + convert (92 MB) | 1,172,174,486 | 13-20 s |
| first-token forward | 1,451,507,350 | 16-24 s |
| total first token | 2,623,681,836 | 29-44 s |

Forward cost: 134,479,872 weights and 90.1 MB of tensor data per token, i.e.
**10.79 guest steps/weight**.  Single-stream throughput is **0.04-0.06
tok/s** (16-24 s/token), plus a one-time load.

### Estimate vs native quant runtimes

These are estimates from weight traffic (90.1 MB/token) and 134.5M MACs,
not measurements on those machines.  For a 135M Q4 model, llama.cpp-class
kernels typically reach:

| target | estimated tok/s | basis |
| --- | ---: | --- |
| AArch64 phone (NEON, 20-50 GB/s) | 20-60 | 4.5-13 ms memory + packed-dot compute |
| x86-64 (AVX2, 50-100 GB/s) | 150-400 | 2-4 ms memory, high packed-MAC rate |
| RISC-V SBC (RVV or scalar) | 3-30 | RVV 256-bit faster; scalar boards slow |
| NaN VM, this phone | 0.04-0.06 | measured 1.45 G guest steps/token |

So the current NaN VM is roughly **300-1,500x slower than phone AArch64**,
**2,500-10,000x slower than x86-64**, and **50-700x slower than typical
RISC-V** for this model.  The gap has two parts: the interpreter plus the
scalar per-weight NaN kernels (10.8 steps/weight).

A hypothetical AOT/JIT NaN compiler running 1.45 G instructions at 1-2 G
instr/s would still need ~0.7-1.5 s/token (0.7-1.4 tok/s), i.e. 15-80x
slower than native packed SIMD, because the weight unpack remains scalar.
Closing that needs vector Q4/Q8 kernels (the ISA already has VDP4B), not
just a faster interpreter.

## Remaining for a text-prompt first run

- Real GPT-2/SmolLM2 BPE over the 49,152-token vocab and 48,900 merges
  (the existing `ntok` is a 24-merge toy).
- Chat template / special tokens.
- Multi-token decode: RoPE tables, KV cache, causal attention over t>1.
- Reference transcript against llama.cpp for a multi-token prompt.

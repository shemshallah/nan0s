# SmolLM2-135M native NaN status

## Model
- SmolLM2-135M-Instruct, 135M params.
- Fixture: `SmolLM2-135M-Instruct-Q4_0.gguf`, 91,893,088 bytes.
- Tensor mix: Q4_0, Q4_1, Q8_0, and F32 norms (not uniform Q4_0).

## Runtime
- Hand-written NaN16 A64 core (`src/native/kan16_a64.xa64`) under QEMU TCG.
- Native GEMV/attention/element kernels are emitted as A64 words and
  executed through `CODELEN`/`EXECN`.
- Portable `nan_cli` C VM runs the ATA load and the scalar path.
- nanix shell (`src/nix/nixsh.nas`) is a separate S1/x86_64 image and is
  not yet wired to the model.
- No self-hosted tcc build is in the model path.

## Memory
- GGUF staging: 91,893,088 B.
- Native arena: 107,606,016 B.
- Fallback: 281,088 B.
- Total model footprint: about 200 MB plus code/plan.
- Portable scratch defaults: KTAB/native flag/RoPE table/MLP save/attention
  scores/forward1 save/native attention at 0x03E33000..0x03E42000, above
  the C-VM arena.  `a64_smol_env.sh` overrides them to
  0x0378F800..0x037B0000, below the A64 512 MiB word window (2026-12-07 fix).

## Measured
- Host matmul benchmark: 16.7-19.1 ms/token, ~52-60 tok/s matmul-only,
  211 tensors.
- A64 native forward: 9-12 s (token 28).
- 4-token prefill: 24-30 s (token 24).
- Incremental decode: 27-28 s (token 24).
- 6-token generation: 40-41 s.
- Full chat text gate: 291-300 s.
- Full ATA load: 1.407G guest steps, 24-25 s on `nan_cli`.
These are QEMU TCG numbers, not real-hardware throughput.

## Working prompt
```
<|im_start|>system
You are a helpful AI assistant named SmolLM, trained by Hugging Face<|im_end|>
<|im_start|>user
What is the capital of France?<|im_end|>
<|im_start|>assistant
```
Output: `The capital of France is Paris`.

Screenshot: `/storage/emulated/0/download/nanix_smol.svg`.

## Remaining
- Portable text now matches the native A64 result
  (`The capital of France is Paris`).  Next: wire the nanix shell/model job
  and start the metadata-driven graph descriptor.
- Native attention scratch is layout-selected (`0x03E40000` portable,
  `0x037B0000` A64) and covered by the portable parity and A64 decode gates.

## Portable VM EXECN (2026-12-06)
- `nan_cli` now implements `CODELEN`/`EXECN` with an A64 trampoline
  (`core/nan_execn.S`), so the portable aarch64 VM can run emitted A64
  element/attention kernels.
- The tiny `a64_execn_test` passes on `nan_cli` (prints O).
- Forcing the native Q4/Q8 GEMV on the product arena segfaults because
  the native GEMV expects physical plan pointers (0x50000000 style),
  while `smol_prepare` stores guest word addresses.  The dispatch is
  reverted to the pointer check; the product GEMV remains scalar.
- The universal 64-bit image should use the scalar path (or a plan with
  physical pointers) so it runs on any CPU; native kernels stay optional.

## Native EXECN benchmark (2026-12-07)

- `nan_cli` can map the native Q4/Q8 arena at `0x50000000`, zero the acts
  scratch at `0x43B00000`, and load the F32/Q4_1 fallback into guest words
  (`--map-file`, `--map-zero`, `--load-words`).
- The emitted A64 GEMV/attention kernels then run as native machine code:
  ChatML text takes about **5-7 s / 353.8M steps**, versus **13m06 / 54.1G**
  for the NaN16 scalar interpreter.
- This is a JIT benchmark, not the final architecture: it still uses the
  per-model native plan/arena fixture.  The product path must be one
  metadata-driven plan with one GEMV kernel; the scalar path is the
  bit-exact reference fallback.

## Portable scalar parity (2026-12-07)

- Fixed arena scratch placement (`SMOL_KTAB`, `SMOL_NATIVE`,
  `SMOL_ROPETAB`, `SMOL_MLPSAVE`, `N1_SCORES`, `smol_forward1` token save,
  native attention scratch) and a one-word stack leak in the native wrappers
  for RMSNorm/add/SwiGLU/attention-1.
- Native fused `nmod_attn_1` scratch is selected per layout
  (`SMOL_ATTSC_MOVZ`: 0x03E40000 portable, 0x037B0000 A64).
- Result vs the f32 oracle for token 1: stage=1 max diff 0, stage=2 max
  diff 0, stage=4 q/kt/vt/ctx max diff 0.
- `smol_scalar_test` now prints `T00000104` (260), matching the oracle.
- Incremental prefill/decode prefix top-1: 260, 282, 260, 28, 30, matching
  the oracle.
- Portable `smol_shell_test` now emits `.e. Paris`, exactly the oracle
  greedy tokens 30/85/30/7042 for the bare prompt.
- Full portable ChatML text (`smol_portable_text_test`) emits
  `The capital of France is Paris` in 13m06 / 54.1G guest steps.
- Gate: `tools/smol_scalar_parity_gate.sh` (fast) and
  `tools/smol_portable_text_gate.sh` (slow end-to-end).

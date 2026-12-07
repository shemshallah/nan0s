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
- Portable scalar path reads the native-packed arena with legacy GGUF
  dots; fix with scalar packing mode, native-layout dots, or C-VM
  `CODELEN`/`EXECN`.
- Wire the nanix shell to the model once the portable path is correct.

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

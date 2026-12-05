# nmodel_gguf — mixed-type tensor -> model GEMV dispatch

Status: implemented and gated (2026-12-04) for Q4_1; Q4_0/Q5/Q8 paths are
shared with the existing kernels.

Files:

- `src/lib/nmodel_gguf.nas` — `nmod_gemv_gguf`.
- `src/tests/ngguf_q4_1_test.nas` — Q4_1 tensor record -> plan -> convert ->
  `nq4_1_gemv`.
- `tools/ngguf_q4_1_gate.sh`.

## API

```
nmod_gemv_gguf r1=tensor record r2=scratch blocks r3=capacity blocks
               r4=rows r5=acts r6=out -> 0/-1
```

It calls `ngguf_tensor_plan` for the family/stride, converts the tensor with
`ngguf_blocks_to_nq4`, then dispatches to `nq4_gemv`, `nq4_1_gemv`,
`nq5_0_gemv`, `nq5_1_gemv` or `nq8_gemv`.  F32/F16/BF16 are rejected here
because they use the plain element path, not a block conversion.

## Proof

The Q4_1 test record is converted twice: once directly and once through
`nmod_gemv_gguf`; both produce exactly `448.0` over all-ones activations.
`ngguf_scale_gate` also routes its Q8_0 record (`-2.0`) and Q4_0 record
(`2.0`) through `nmod_gemv_gguf`, so Q4_0/Q4_1/Q8_0 dispatch is covered.

Exact outputs:

```
nq4_1: PASS (expanded Q4_1 f32 d/m, low/high nibbles, y=d*q+m, 32-boundary NaN)
ngguf_q4_1: PASS (parse dtype 3, f16 d/m -> f32, payload copy, dot/GEMV 448.0, nmod mixed-type dispatch 448.0)
ngguf_scale: PASS (... nmod dispatch -2.0/2.0 ...)
```

## Remaining

1. A real 272-tensor SmolLM2 loader that walks every tensor record and calls
   this dispatcher with per-row block counts.
2. F32/F16/BF16 element GEMV dispatch.
3. 64-bit tensor views for ranges above 4 GiB.

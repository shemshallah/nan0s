# nmod_layer1 — first composed transformer layer

Status: implemented and gated (2026-12-04).  Single token, single head, dim 32;
`nmod_stack` applies N contexts and a 2-layer stack is gated.

Files:

- `src/lib/nmodel_layer.nas` — `nmod_layer1`.
- `src/tests/nmod_layer1_test.nas`.
- `tools/nmod_layer1_gate.sh`.

## Composition

```
RMSNorm(x)
  -> V projection
  -> single-token attention context (= V)
  -> Wo projection
  -> residual
  -> RMSNorm
  -> gate/up projections
  -> SwiGLU
  -> down projection
  -> residual
```

The function uses the real `nmod_rmsnorm`, `nq4_gemv_n`, `nmod_add`,
`nmod_swiglu` and `nmod_add` path.  It is explicitly one token: the attention
context is V because a single-token softmax is 1.  Multi-token causal
attention and GQA are separate gates.

## Context

32 caller words: magic `NLY1`, dim, eps, x, norm1 weight, V blocks, Wo blocks,
norm2 weight, gate/up/down blocks, rows, blocks-per-row, norm/gate/up/out
buffers.

## Proof

x = 2.0, norm weights = 1, eps = 0:

```
RMSNorm(x) = 1.0
V/Wo identity -> context 1.0
residual -> x = 3.0
RMSNorm(3.0) = 1.0
gate = 0, up = 1 -> SwiGLU = 0
down = 0
residual -> x = 3.0
```

All 32 elements are exactly `0x40400000`.

```
O
nmod_layer1: PASS (1 layer x=3.0; 2-layer stack x=4.0)
```

`nmod_stack` walks a 32-word context array; with two identical contexts the
residual path adds 1.0 per layer, so x goes 2 -> 3 -> 4.

## Next

1. Multi-token causal attention and two-head/GQA.
2. Non-zero SiLU values (current gate uses zero gate for exactness).
3. Layer over real GGUF tensor records and multi-block rows.
4. Stack 30 layers and compare a full model token step.

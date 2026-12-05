# nmod_layer_gqa — GQA attention + SwiGLU MLP layer

Status: implemented and gated (2026-12-04).  Two tokens, 3 Q / 1 KV, model 96.

Files:

- `src/lib/nmod_layer_gqa.nas` — `nmod_layer_gqa` and
  `nmod_layer_gqa_stack`.
- `src/tests/nmod_layer_gqa_test.nas`.
- `tools/nmod_layer_gqa_gate.sh`.

## Composition

```
nmod_gqa:
  per token Q1/Q2/Q3, shared K/V, causal contexts, concat, Wo, residual

MLP, per token:
  RMSNorm -> gate/up -> SwiGLU -> down -> residual
```

## Proof

Two tokens `x0=2`, `x1=4`; 3 Q / 1 KV, model 96/head 32; Wq/Wk zero,
`Wv=[I32|0|0]`, `Wo=I96`, zero MLP gate.

```
GQA contexts = 1 -> residual x=3/5
SwiGLU/down   = 0 -> residual stays 3/5
```

```
O
nmod_layer_gqa: PASS (2 tokens, 3Q/1KV GQA + MLP, residual x=3/5)
```

`nmod_layer_gqa_stack` applies N contexts and is ready for the 30-layer
real-model stack.

## Next

1. Multi-token 9 Q / 3 KV at model 576/head 64 with a bounded step budget.
2. Run the 30-layer GQA layer stack over real SmolLM2 tensors.
3. Real checkpoint/token comparison.

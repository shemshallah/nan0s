# nmod_layer_mt — multi-token attention + SwiGLU MLP layer

Status: implemented and gated (2026-12-04).  One head, dim 32, two tokens;
`nmod_layer_mt_stack` applies N contexts; 2-layer and 30-layer stacks are
gated.

Files:

- `src/lib/nmod_layer_mt.nas` — `nmod_layer_mt`.
- `src/tests/nmod_layer_mt_test.nas`.
- `tools/nmod_layer_mt_gate.sh`.

## Composition

```
nmod_attn_layer:
  per token RMSNorm -> Q/K/V projections -> causal attention -> Wo -> residual

MLP, per token:
  RMSNorm -> gate = Wgate*norm
          -> up   = Wup*norm
          -> SwiGLU
          -> down = Wdown*gate
          -> residual
```

The attention half is the gated `nmod_attn_layer`; the MLP half uses
`nmod_rmsnorm`, `nq4_gemv_n`, `nmod_swiglu`, `nmod_add`.

## Proof

Two tokens `x0=2`, `x1=4`; Wq/Wk zero, Wv/Wo identity, gate zero.  Attention
makes `x0=3`, `x1=5`; the zero-gate MLP adds nothing, so the final state is
`3/5`.

```
O
nmod_layer_mt: PASS (1 layer x=3/5, 2-layer x=4/6, 30-layer x=32/34)
```

With identical contexts every layer adds another 1.0 to each token through
the attention residual, so x goes 2/4 -> 3/5 -> 4/6, and 30 layers give
32/34.

## Next

1. GQA: two heads, then 9 Q / 3 KV at dim 64.
2. Non-zero MLP gate values (current gate uses zero for exactness).
3. Stack 30 layers over real SmolLM2 tensor records with dim 576/1536
   (`nmod_layer_mt_stack` already gates a 2-layer stack).
4. Full 272-tensor walk and token-level comparison.

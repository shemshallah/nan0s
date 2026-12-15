# nmod_attn_layer — two-token Q/K/V attention sublayer

Status: implemented and gated (2026-12-04).  One head, dim 32, two tokens.

Files:

- `src/lib/nmod_attn_layer.nas` — `nmod_attn_layer`.
- `src/tests/nmod_attn_layer_test.nas`.
- `tools/nmod_attn_layer_gate.sh`.

## Composition

For each token:

```
RMSNorm(x_t) -> Q_t = Wq * norm_t
             -> K_t = Wk * norm_t
             -> V_t = Wv * norm_t
```

Then `nmod_attn(Q, K, V, n, dim, ctx, causal=1)`, followed per token by
`out_t = Wo * ctx_t` and `x_t += out_t`.

The projection loops use `nq4_gemv_n`; the attention math is `nmod_attn`.

## Proof

Two tokens `x0=2`, `x1=4`; Wq/Wk zero, Wv/Wo identity.  Constant rows make
RMSNorm exactly 1, so `V0=V1=1`, causal contexts are `1.0` and `(1+1)/2=1.0`,
and the residuals are `x0=3`, `x1=5`.

```
O
nmod_attn_layer: PASS (2 tokens, per-token RMSNorm/Q/K/V, causal attn, Wo, residual x=3/5)
```

## Notes

The earlier failing probe was two test bugs: the layer dereferenced pointers
held in scratch instead of passing them, and the test expected RMSNorm(4)=2
when a constant row normalizes to 1.  Both are fixed.

## Next

1. Multi-head/GQA: 9 Q / 3 KV at dim 64.
2. Combine this attention sublayer with the SwiGLU MLP into a multi-token
   layer and stack 30 layers.
3. Real SmolLM2 tensor records and dim 576/1536.

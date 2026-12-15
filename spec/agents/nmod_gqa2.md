# nmod_gqa2 — two-query-head / one-KV-head GQA sublayer

Status: implemented and gated (2026-12-04).  Model dim 64, head dim 32.

Files:

- `src/lib/nmod_gqa2.nas` — `nmod_gqa2`.
- `src/tests/nmod_gqa2_test.nas`.
- `tools/nmod_gqa2_gate.sh`.

## Composition

Per token:

```
RMSNorm(x_t)
Q1_t = Wq1 * norm_t      Q2_t = Wq2 * norm_t
K_t  = Wk  * norm_t      V_t  = Wv  * norm_t    (shared)
ctx1 = attn(Q1, K, V)    ctx2 = attn(Q2, K, V)
concat_t = ctx1 || ctx2
out_t = Wo * concat_t
x_t += out_t
```

This is the first grouped-query shape: two query heads share one K/V head.
The Q/K/V projections use `nq4_gemv_n`; attention uses `nmod_attn`.

## Proof

`x=2` (64 dims), `Wq1=Wq2=Wk=0`, `Wv=[I32|0]`, `Wo=I64`:

```
RMSNorm = 1
V = 1 for both heads
ctx1 = ctx2 = 1
concat = 1 (64)
Wo * concat = 1
residual x = 3 (all 64)
```

```
O
nmod_gqa2: PASS (2 Q heads, shared K/V, concat+Wo, residual x=3)
```

## Also unlocked

`nmod_rmsnorm` now accepts dim up to 4096 (`NMD_RMS_MAX`); `nmod_forward` keeps
its 32-word fixed-buffer limit.  This is required for model dim 576/1536.

## Next

1. Real 9 Q / 3 KV GQA over dim 576 with head dim 64.
2. Multi-token, non-zero-score GQA exactness.
3. Wire GQA into the multi-token layer and 30-layer stack.
4. Real SmolLM2 tensor records and token comparison.

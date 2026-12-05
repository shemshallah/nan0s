# nmod_gqa — 3-query / 1-KV grouped-query attention

Status: implemented and gated (2026-12-04).  One token, model dim 96, head 32.

Files:

- `src/lib/nmod_gqa.nas` — `nmod_gqa`.
- `src/tests/nmod_gqa_test.nas`.
- `tools/nmod_gqa_gate.sh`.

## Shape

```
n_q = 3 query heads
n_kv = 1 KV head
group = n_q / n_kv = 3
head_dim = 32
model_dim = n_q * head_dim = 96
```

Each query head has its own `Wq[h]`; `Wk[0]` and `Wv[0]` are projected once
and shared by all three query heads.  Contexts are laid out in head order,
which is the 96-word Wo input for one token.

## Proof

`x=2`, `Wq0/1/2=Wk=0`, `Wv=[I32|0|0]`, `Wo=I96`:

```
norm = 1
V = 1 (shared)
ctx0 = ctx1 = ctx2 = 1
concat = 1 (96)
Wo * concat = 1
residual x = 3 (all 96)
```

```
O
nmod_gqa: PASS (3 Q heads share 1 KV head, concat+Wo, residual x=3)
```

This validates the grouping arithmetic and shared K/V path.  A real-shape
one-token 9 Q / 3 KV gate is also green (`nmod_gqa_9_3_gate`: model 576,
head 64, zero Wq/Wk, shared Wv, identity Wo -> x=3).  Multi-token GQA is gated at 3 Q / 1 KV (`nmod_gqa_mt_gate`) and at the real
9 Q / 3 KV shape (`nmod_gqa_9_3_mt_gate`: model 576/head 64, two tokens ->
x=3/5) after unrolling the Q4 dot.

## Next

1. Wire the 9/3 GQA layer into the 30-layer stack.
2. Real SmolLM2 tensor records and token comparison.
3. Unroll Q4_1/Q5/Q8/Q4_K/Q6_K dots.

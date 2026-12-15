# nmod_attn — multi-token causal attention over f32 Q/K/V

Status: implemented and gated (2026-12-04).  Single head.

Files:

- `src/lib/nmod_attn.nas` — `nmod_attn`.
- `src/tests/nmod_attn_test.nas`.
- `tools/nmod_attn_gate.sh`.

## API

```
nmod_attn r1=q r2=k r3=v r4=n_tokens r5=dim r6=out r7=causal -> 0/-1
```

Q/K/V are `n_tokens * dim` f32 row-major.  Scores are
`QK^T / sqrt(dim)`; softmax is f32; output is `sum_s p_s * V_s`.  Causal=1
limits token `t` to keys `s <= t`.  Limits: 1..8 tokens, dim 1..64.

Scores live at `0x5560` (8x8), temps at `0x55A0`.

## Proof

Q=K=0 gives uniform scores; V rows are all 1/2/3/4.

```
causal:     token outputs 1.0, 1.5, 2.0, 2.5
non-causal: every token   2.5
```

```
O
nmod_attn: PASS (causal 1.0/1.5/2.0/2.5, non-causal 2.5)
```

## Why this matters

`nmod_layer1` used the single-token shortcut context=V.  This is the first
real multi-token causal attention path: scores, max, exp/sum, weighted V, and
per-token outputs.

## Next

1. Q/K projections and per-token V for a full attention sublayer.
2. Multi-head/GQA: 9 Q / 3 KV at dim 64.
3. Integrate into a multi-token layer with residuals and MLP.
4. Fused causal-mask/softmax kernel for throughput.

# nq4_fast — unrolled native Q4_0 dot

Status: implemented and gated (2026-12-05).

`src/lib/nq4.nas`'s `nq4_dot32` previously called `nq4_dequant` once per
weight.  It is now a fully unrolled 32-weight loop:

- loads the f32 scale and the four packed payload words once;
- extracts each nibble with constant shifts/masks;
- computes `scale*(q-8)`, multiplies by the activation and accumulates in
  the same `i=0..31` f32 order.

No C, no host code, no vector widening; it is still the exact scalar
reference.  The arithmetic order is unchanged, so the existing `nq4_gate`
and all Q4 users pass bit-for-bit.

Q4_1, Q5_0, Q5_1 and Q8_0 dots are also unrolled now.  Their exact gates
remain green (`nq4_1_dot_gate`, `nq5_gate`, `nq4_gate`).  Q4_K and Q6_K still
call their per-weight dequant reference and are the remaining unroll target.

Measured effect on the real-shape 9Q/3KV one-token GQA gate:

```
before: 62,667,719 guest steps
after:   9,029,599 guest steps   (~6.9x fewer)
```

This is what made the two-token 9Q/3KV gate feasible:

```
nmod_gqa_9_3_mt: PASS (2 tokens, model 576/head 64, 9Q/3KV, transpose, x=3/5)
```

Next: unroll Q4_1/Q5/Q8/Q4_K/Q6_K dots and wire the fast path into the real
model loader.

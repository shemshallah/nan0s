# nq4_fast — fully unrolled native quant dots

Status: implemented and gated (2026-12-05).

Every dot kernel in `src/lib/nq4.nas` is now a fully unrolled native NaN
body.  None of them calls a per-weight dequant reference any more:

| block | dot | weights | layout |
| --- | --- | --- | --- |
| Q4_0 | `nq4_dot32` | 32 | f32 scale + 16 packed bytes |
| Q4_1 | `nq4_1_dot32` | 32 | f32 d/m + 16 packed bytes |
| Q5_0 | `nq5_0_dot32` | 32 | f32 d + qh + 16 packed bytes |
| Q5_1 | `nq5_1_dot32` | 32 | f32 d/m + qh + 16 packed bytes |
| Q8_0 | `nq8_dot32` | 32 | f32 scale + 32 int8 |
| Q4_K | `nq4k_dot256` | 256 | f16 d/dmin, 6-bit scales, 128 packed bytes |
| Q6_K | `nq6k_dot256` | 256 | byte-addressed ql/qh/scales, f16 d |

The 32-weight dots load the scale/payload words once and extract each
nibble or byte with constant shifts/masks.  The 256-weight dots unroll all
eight sub-blocks:

- Q4_K computes the 6-bit scale/min pair per sub-block, then 32 terms with
  constant payload words.
- Q6_K uses constant byte offsets into the 210-byte block (`ql` 0..127,
  `qh` 128..191, scales 192..207, `d` at 208), a branchless `SHL/SAR`
  sign-extension for the int8 scale, and one accumulator in `i=0..255`
  order.

No C, no host code, no vector widening; the arithmetic order is unchanged,
so every exact gate stays bit-for-bit green.

## Measured

Real-shape 9Q/3KV one-token GQA gate (Q4_0 weights):

```
before: 62,667,719 guest steps
after:   9,029,599 guest steps   (~6.9x fewer)
```

Self-test images (3 dots + GEMV, includes harness overhead):

```
nq4k_dot_test: 741,298 -> 19,613 steps  (~37.8x fewer)
nq6k_dot_test: 177,144 -> 26,229 steps  (~6.8x fewer)
```

This is what made the two-token 9Q/3KV gate feasible:

```
nmod_gqa_9_3_mt: PASS (2 tokens, model 576/head 64, 9Q/3KV, transpose, x=3/5)
```

## Gates

```
nq4: PASS (Q4_0/Q8_0 32-weight blocks, exact dots, 2-row GEMV)
nq4_1_dot: PASS (Q4_1 y=d*q+m dot 448/224, 2-row GEMV 448/448)
nq5: PASS (Q5_0/Q5_1 exact dequant, 29.5/49.75 dots, 2-row GEMV)
nq4k_dot: PASS (Q4_K dots 8136/4184/12160, 2-row GEMV 8136/8136)
nq6k_dot: PASS (Q6_K dots -1820/764/1104, 2-row GEMV -1820/-1820)
ngguf_q4k: PASS (parse/copy, dot 8136.0, nmod dispatch 8136.0)
ngguf_q6k: PASS (parse/copy, dot -1820.0, nmod dispatch -1820.0)
```

Next: wire the fast dots into the real SmolLM2 tensor walk and full model
stack; keep Q5_K/Q8_K parser variants as a later frontier.

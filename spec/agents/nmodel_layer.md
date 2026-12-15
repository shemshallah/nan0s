# nmodel_layer — add/scale/SiLU/SwiGLU primitives

Status: implemented and gated (2026-12-04).

Files:

- `src/lib/nmodel.nas` — `nmod_add`, `nmod_scale`, `nmod_silu`, `nmod_swiglu`.
- `src/tests/nmodel_layer_test.nas`.
- `tools/nmodel_layer_gate.sh`.

## API

```
nmod_add    r1=dst r2=src r3=n -> 0/-1   dst[i] += src[i]
nmod_scale  r1=dst r2=scale_bits r3=n -> 0/-1
nmod_silu   r1=x r2=n -> 0/-1            x = x / (1 + exp(-x))
nmod_swiglu r1=gate r2=up r3=n -> 0/-1   gate = silu(gate) * up
```

## Proof

With `dst=[1,2,3]` and `src=[0.5,0.25,0]`:

```
add   -> [1.5, 2.25, 3.0]   (0x3FC00000, 0x40100000, 0x40400000)
scale -> [3.0, 4.5, 6.0]    (0x40400000, 0x40900000, 0x40C00000)
SiLU(0) = 0
zero gate/up SwiGLU = 0
```

Exact output:

```
O
nmodel_layer: PASS (add 1.5/2.25/3.0, scale 3/4.5/6, SiLU(0)=0, zero SwiGLU)
```

The earlier "doubling" was a test-expectation bug: the scale check was written
against the pre-add values.  The primitives themselves are correct.  Non-zero
SiLU is now gated against host f32 reference bits: `SiLU(1)=0x3F3B26A8`,
`SiLU(-1)=0xBE89B2B1`, `SwiGLU(1,2)=0x3FBB26A8`.

## Remaining

1. Layer composition: RMSNorm -> attention -> residual -> RMSNorm -> SwiGLU
   MLP -> residual, with the real tensor table.

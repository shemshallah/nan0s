# nmod_layer1_gguf — first layer over parsed GGUF tensor records

Status: implemented and gated (2026-12-04).  Single token, single head, dim 32.

Files:

- `src/lib/nmodel_layer_gguf.nas` — `nmod_layer1_gguf`.
- `src/tests/nmod_layer1_gguf_test.nas` — five Q4_0 `[32,32]` tensors in one
  GGUF image.
- `tools/nmod_layer1_gguf_gate.sh`.

## Composition

Same as `nmod_layer1`, but every projection is a **parsed GGUF tensor record**:

```
RMSNorm -> nmod_gemv_gguf_tensor(V record)
        -> nmod_gemv_gguf_tensor(Wo record) -> residual
        -> RMSNorm
        -> nmod_gemv_gguf_tensor(gate record)
        -> nmod_gemv_gguf_tensor(up record) -> SwiGLU
        -> nmod_gemv_gguf_tensor(down record) -> residual
```

`nmod_gemv_gguf_tensor` derives rows and blocks-per-row from the tensor dims
and converts the tensor into the scratch buffer before GEMV.

## Proof

Five Q4_0 `[32,32]` tensors: V/Wo/up/down identity, gate zero.

```
x=2.0 -> RMSNorm=1.0 -> V=1 -> Wo*V=1 -> residual x=3.0
      -> RMSNorm=1.0 -> gate=0, up=1 -> SwiGLU=0 -> down=0 -> x=3.0
```

```
O
nmod_layer1_gguf: PASS (5 parsed Q4_0 tensors, RMSNorm/attention/MLP/residual -> x=3.0)
```

## Next

1. Multi-token causal attention / GQA.
2. Real SmolLM2 tensor records and dim 576/1536 blocks-per-row.
3. Stack 30 layers and compare a full model token step.

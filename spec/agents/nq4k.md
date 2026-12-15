# nq4k — Q4_K 256-weight super-block dequantization

Status: Q4_K dequantization, dot and 2-row GEMV implemented and gated
(2026-12-04).  Fused dot, Q6_K and `nmodel` wiring remain.

Files (raw NaN product code, zero C):

- `src/lib/nq4.nas` — added `nq4k_dequant` and the `nq4k_byte` helper.
  Existing Q4_0/Q5/Q8 entry points are unchanged.
- `src/tests/nq4k_test.nas` — one synthetic llama.cpp-layout Q4_K block and
  selected indices covering every sub-block and both packing paths.
- `tools/nq4k_gate.sh`.

## Block layout

A Q4_K super-block is 36 word-aligned guest words (144 bytes, 256 weights):

```
bytes 0..1    f16 super-scale d
bytes 2..3    f16 super-min dmin
bytes 4..15   12 packed 6-bit scale/min bytes
bytes 16..143 128 bytes, 256 4-bit weights
```

For sub-block `j` (32 weights), with 6-bit scale `s` and min `m`:

```
y = f16(d) * s * q - f16(dmin) * m      q in 0..15
```

The 6-bit packing follows llama.cpp's `get_scale_min_k4`: `j<4` uses the low
six bits of `scales[j]`/`scales[j+4]`; `j>=4` takes four low bits from
`scales[j+4]` and two high bits from `scales[j-4]`/`scales[j]`.  The weight
nibbles are packed in 64-weight groups: 32 qs bytes per group, low nibble for
the even sub-block and high nibble for the odd sub-block.

The function copies the block to `NQ_TMP+40..+75` so byte extraction uses the
existing `nq_byte` helper, then returns one f32 bit pattern.  Index `>= 256`
returns the canonical NaN `0x7FC00000`.

## Proof

`tools/nq4k_gate.sh` builds a block with:

```
d = 1.0, dmin = 0.5
scale[0..7] = 1..8, min[0..7] = 0..7
qs[i] = (i*0x1D + 0x23) & 0xFF
```

and checks the scalar reference at indices
`0,1,31,32,33,63,64,65,95,96,127,128,159,192,223,255,256`.
This covers all eight sub-blocks, both 6-bit packing paths, low/high nibbles,
a negative result (`0xBF800000`), and the boundary NaN.

Exact output:

```
O
nq4k: PASS (Q4_K f16 d/dmin, 6-bit packed scales/mins, all 8 sub-blocks, both nibbles, 256-boundary NaN)
```

## Dot and GEMV

`nq4k_dot256` is the exact reference accumulation in `i=0..255` order (it
calls `nq4k_dequant` per weight for now).  `tools/nq4k_dot_gate.sh` proves
all-ones `8136.0`, alternating `4184.0`, ramp `12160.0` and a 2-row GEMV
returning `8136/8136`.  `tools/ngguf_q4k_gate.sh` proves a minimal GGUF
Q4_K tensor parses (dtype 12, 1 block, size 144), copies all 36 words, and
dispatches through `nmod_gemv_gguf` to the same `8136.0`.  The fused dequant/dot path can replace the per-weight
calls after this reference is pinned.

## Why this matters

Real 8B/70B GGUFs are usually Q4_K_M/Q5_K_M/Q6_K, not Q4_0.  The current
loader already handles Q4_0/Q5_0/Q5_1/Q8_0/BF16; Q4_K dequantization is the
first half of L1b in `spec/FRONTIER_LADDER.md`.  The next step is the packed
dot/GEMV over the same layout so `nmodel` can consume a real K-quant tensor
without expanding it.

## Frontier ideas

1. **Fuse dequant into dot.**  Keep the 4-bit payload packed, accumulate
   `sum(q_i * a_i)` per 32-weight sub-block, then apply `d*s` and `dmin*m`
   once.  This is the performance-critical path; the current dequant is the
   exact reference.
2. **Q6_K next.**  Q6_K uses 16 8-bit scales and 6-bit packed values; it is
   the other half of Q4_K_M/Q6_K mixtures and the usual output-layer type.
3. **64-bit tensor views.**  A Q4_K super-block is 144 bytes; K-quant tensors
   cross 4 GiB.  The dot path must take `(lo,hi)` byte offsets and never
   truncate a block address.
4. **Block-level checksum.**  Store a per-super-block hash so a model loader
   can verify a 144-byte block before dequantizing it; this is a cheap
   integrity boundary for untrusted model files.

# nq6k — byte-addressed Q6_K dequantization

Status: dequantization, dot and 2-row GEMV implemented and gated (2026-12-04).
GGUF dtype 14 and model wiring remain.

Files:

- `src/lib/nq4.nas` — `nq6k_dequant`.
- `src/tests/nq6k_test.nas` — one 210-byte block, selected indices.
- `tools/nq6k_gate.sh`.

## Why byte-addressed

A Q6_K block is 210 bytes (ql 128, qh 64, scales 16, f16 d 2), so consecutive
blocks are not word-aligned.  `nq6k_dequant` therefore takes a **byte address**
and reads with `LDB`; `nq4k_dequant` takes a word address because its block is
144 bytes.

## Layout and formula

For index `i`:

```
n = i / 128; r = i % 128; l = r % 32; part = r / 32; is = l / 16
ql_byte = ql[n*64 + l + (part & 1)*32]
qh_byte = qh[n*32 + l]
q = 6-bit value from ql_byte/qh_byte, part selects the shift (0,2,4,6)
scale = signed int8 scales[n*8 + is + 2*part]
y = f16(d) * scale * (q - 32)
```

## Proof

The gated block uses `ql[i]=(i*0x1D+0x23)&0xFF`, `qh[i]=(i*7+0x11)&0xFF`,
`scales=1..16`, `d=1.0`.  Selected indices cover both 128-weight groups, all
four parts, both nibble halves, a negative value (`-13.0`) and the
256-boundary NaN.

Exact output:

```
O
nq6k: PASS (byte-addressed Q6_K, both groups, four parts, signed scales, 256-boundary NaN)
```

## Dot and GEMV

`nq6k_dot256` accumulates in `i=0..255` order in the same way as the Q4_K
reference.  `nq6k_gemv` takes an explicit **row stride** in bytes because a
raw Q6_K block is 210 bytes while a converted/padded scratch block is 212.
`tools/nq6k_dot_gate.sh` proves all-ones `-1820.0`, alternating `764.0`, ramp
`1104.0`, and a 2-row GEMV returning `-1820/-1820` with stride 212.

## Remaining

1. GGUF dtype 14 parse/copy; the block stride stays 210 bytes, so the tensor
   view must carry a byte base and the copied 212-byte scratch slot keeps the
   stride explicit.
2. Wire Q6_K into `nmod_gemv_gguf` and a real Q4_K_M/Q6_K model.

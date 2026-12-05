# nq_gemv_n — multi-block-per-row GEMV

Status: implemented and gated (2026-12-04).

Files:

- `src/lib/nq4.nas` — `nq_gemv_n` plus Q4_0/Q4_1/Q5_0/Q5_1/Q8_0/Q4_K/Q6_K
  `*_gemv_n` wrappers.
- `src/tests/nq_gemv_n_test.nas` — two rows, two Q4_1 blocks per row.
- `tools/nq_gemv_n_gate.sh`.
- `src/lib/nmodel_gguf.nas` — `nmod_gemv_gguf_n` carries `blocks_per_row`.

## Why

Every GEMV kernel previously advanced one block per row, so it only worked
when the input dimension was 32 (Q4/Q5/Q8) or 256 (Q4_K/Q6_K).  SmolLM2 has
dim 576/1536 and 9/3 heads, so a row needs 18 or 48 32-weight blocks (or
several 256-weight super-blocks).  `nq_gemv_n` loops blocks inside a row:

```
nq_gemv_n r1=blocks r2=rows r3=blocks_per_row r4=acts r5=out
           r6=stride words r7=dot function -> 0/-1
```

It accumulates the per-block dots in f32 order and writes one output per row.
The wrappers fix the stride and dot function:

| Family | stride words | dot |
| --- | ---: | --- |
| Q4_0 | 5 | `nq4_dot32` |
| Q4_1 | 6 | `nq4_1_dot32` |
| Q5_0 | 6 | `nq5_0_dot32` |
| Q5_1 | 7 | `nq5_1_dot32` |
| Q8_0 | 9 | `nq8_dot32` |
| Q4_K | 36 | `nq4k_dot256` |
| Q6_K | 53 (padded) | `nq6k_dot256_w` |

## Proof

Two rows × two Q4_1 blocks per row with all-ones acts:

```
row dot = 448 + 448 = 896.0 -> 0x44600000
```

`nq_gemv_n` returns `896/896`; blocks_per_row=0 returns -1.  The Q4_K/Q6_K
256-weight path is also gated: two blocks per row gives `16272.0` and
`-3640.0` (`nq_gemv_n_256_gate`).  Existing single-block gates (`nq4`, `nq4_1_dot`, `nq4k_dot`, `nq6k_dot`) and the
GGUF dispatch gates remain green.

## Remaining

1. ~~Derive rows/bpr from the GGUF shape~~ — `nmod_gemv_gguf_tensor` now reads
dims[0]/dims[1] and is gated by `ngguf_shape_gate` (Q4_1 [64,2] -> 896/896).
2. The per-row dot loop is still reference-speed; a fused multi-block kernel
   is the performance path.

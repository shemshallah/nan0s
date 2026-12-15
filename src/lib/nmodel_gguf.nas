; nmodel_gguf.nas - mixed-type GGUF tensor -> model GEMV dispatch.
;
; This is the bridge between ngguf's per-tensor plan/conversion and nmodel's
; quantized GEMV kernels.  The caller supplies a scratch buffer large enough
; for the converted blocks, the number of output rows and the blocks per row.
;
; API:
;   nmod_gemv_gguf   r1=record r2=scratch r3=capacity(blocks)
;                    r4=rows r5=acts r6=out -> 0/-1
;   nmod_gemv_gguf_n r1=record r2=scratch r3=capacity(blocks)
;                    r4=rows r5=blocks_per_row r6=acts r7=out -> 0/-1
;   nmod_gemv_gguf_tensor r1=record r2=scratch r3=capacity(blocks)
;                    r4=acts r5=out -> 0/-1 (rows/bpr from GGUF dims)
;
; Supported families: Q4_0 (5-word), Q4_1 (6), Q5_0 (6), Q5_1 (7), Q8_0 (9),
; Q4_K (36-word super-block), Q6_K (53-word padded slot).
; F32/F16/BF16 are rejected here; they use the plain element path, not a
; block conversion.  The tensor's view/abs range must be below 4 GiB for the
; current ngguf conversion.
;
; Scratch: 0x5500..0x5508 (above nmodel 0x5400, below ngguf 0x5800).

.include "nmodel.nas"
.include "ngguf.nas"

.equ NMG 0x5500

; One-row-per-matrix-block compatibility wrapper.
nmod_gemv_gguf:
  ADD r7,r6,r0
  ADD r6,r5,r0
  MOVI r5,1
  JMP @nmod_gemv_gguf_n

; Derive rows and blocks-per-row from the tensor shape, then dispatch.
; dims[0] is the input dimension, dims[1] is the number of rows.
nmod_gemv_gguf_tensor:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NMG+10
  ST r2,r0,#NMG+11
  ST r3,r0,#NMG+12
  ST r4,r0,#NMG+13
  ST r5,r0,#NMG+14
  LD r1,r0,#NMG+10
  CALL @ngguf_tensor_plan
  CMP r1,r0
  JMP[EQ] @nmgt_fail
  MOVI r2,6
  CMP r1,r2
  JMP[EQ] @nmgt_fail
  MOVI r2,7
  CMP r1,r2
  JMP[EQ] @nmgt_fail
  MOVI r2,8
  CMP r1,r2
  JMP[EQ] @nmgt_fail
  ST r1,r0,#NMG+15
  ; block elements: 32 for families 1..5, 256 for 9/10
  LD r1,r0,#NMG+15
  MOVI r2,5
  CMP r1,r2
  JMP[LE] @nmgt_32
  MOVI r2,256
  JMP @nmgt_be
nmgt_32:
  MOVI r2,32
nmgt_be:
  LD r1,r0,#NMG+10
  LD r3,r1,#NG_T_DIMS+1
  CMP r3,r0
  JMP[NE] @nmgt_fail
  LD r3,r1,#NG_T_DIMS+3
  CMP r3,r0
  JMP[NE] @nmgt_fail
  LD r3,r1,#NG_T_DIMS
  MOVI r4,0
  DIVU r5,r3,r2
  MUL r4,r5,r2
  CMP r4,r3
  JMP[NE] @nmgt_fail
  ; rows = dims[1] lo, must be nonzero and hi zero
  LD r3,r1,#NG_T_DIMS+3
  CMP r3,r0
  JMP[NE] @nmgt_fail
  LD r4,r1,#NG_T_DIMS+2
  CMP r4,r0
  JMP[EQ] @nmgt_fail
  ; call _n with r4=rows r5=bpr r6=acts r7=out
  LD r1,r0,#NMG+10
  LD r2,r0,#NMG+11
  LD r3,r0,#NMG+12
  LD r6,r0,#NMG+13
  LD r7,r0,#NMG+14
  CALL @nmod_gemv_gguf_n
  JMP @nmgt_out
nmgt_fail:
  LA r1,0xFFFFFFFF
nmgt_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

nmod_gemv_gguf_n:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NMG+0
  ST r2,r0,#NMG+1
  ST r3,r0,#NMG+2
  ST r4,r0,#NMG+3
  ST r5,r0,#NMG+4
  ST r6,r0,#NMG+5
  ST r7,r0,#NMG+6
  CMP r4,r0
  JMP[LE] @nmg_fail
  CMP r5,r0
  JMP[LE] @nmg_fail

  LD r1,r0,#NMG+0
  CALL @ngguf_tensor_plan
  CMP r1,r0
  JMP[EQ] @nmg_fail
  MOVI r2,6
  CMP r1,r2
  JMP[EQ] @nmg_fail
  MOVI r2,7
  CMP r1,r2
  JMP[EQ] @nmg_fail
  MOVI r2,8
  CMP r1,r2
  JMP[EQ] @nmg_fail
  ST r1,r0,#NMG+7

  LD r1,r0,#NMG+0
  LD r2,r0,#NMG+1
  LD r3,r0,#NMG+2
  LD r5,r0,#NMG+7
  MOVI r6,9
  CMP r5,r6
  JMP[EQ] @nmg_conv_q4k
  MOVI r6,10
  CMP r5,r6
  JMP[EQ] @nmg_conv_q6k
  CALL @ngguf_blocks_to_nq4
  JMP @nmg_conv_done
nmg_conv_q4k:
  CALL @ngguf_q4k_to_blocks
  JMP @nmg_conv_done
nmg_conv_q6k:
  CALL @ngguf_q6k_to_blocks
nmg_conv_done:
  CMP r1,r0
  JMP[LT] @nmg_fail

  LD r5,r0,#NMG+7
  MOVI r6,1
  CMP r5,r6
  JMP[EQ] @nmg_q4
  MOVI r6,2
  CMP r5,r6
  JMP[EQ] @nmg_q41
  MOVI r6,3
  CMP r5,r6
  JMP[EQ] @nmg_q50
  MOVI r6,4
  CMP r5,r6
  JMP[EQ] @nmg_q51
  MOVI r6,5
  CMP r5,r6
  JMP[EQ] @nmg_q8
  MOVI r6,9
  CMP r5,r6
  JMP[EQ] @nmg_q4k
  MOVI r6,10
  CMP r5,r6
  JMP[EQ] @nmg_q6k
  JMP @nmg_fail

nmg_q4:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  LD r5,r0,#NMG+6
  CALL @nq4_gemv_n
  JMP @nmg_done
nmg_q41:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  LD r5,r0,#NMG+6
  CALL @nq4_1_gemv_n
  JMP @nmg_done
nmg_q50:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  LD r5,r0,#NMG+6
  CALL @nq5_0_gemv_n
  JMP @nmg_done
nmg_q51:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  LD r5,r0,#NMG+6
  CALL @nq5_1_gemv_n
  JMP @nmg_done
nmg_q8:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  LD r5,r0,#NMG+6
  CALL @nq8_gemv_n
  JMP @nmg_done
nmg_q4k:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  LD r5,r0,#NMG+6
  CALL @nq4k_gemv_n
  JMP @nmg_done
nmg_q6k:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  LD r5,r0,#NMG+6
  CALL @nq6k_gemv_n
nmg_done:
  CMP r1,r0
  JMP[NE] @nmg_fail
  MOVI r1,0
  JMP @nmg_out
nmg_fail:
  LA r1,0xFFFFFFFF
nmg_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

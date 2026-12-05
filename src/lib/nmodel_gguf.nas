; nmodel_gguf.nas - mixed-type GGUF tensor -> model GEMV dispatch.
;
; This is the bridge between ngguf's per-tensor plan/conversion and nmodel's
; quantized GEMV kernels.  The caller supplies a scratch buffer large enough
; for the converted blocks and the number of output rows.
;
; API:
;   nmod_gemv_gguf r1=tensor record r2=scratch blocks r3=scratch capacity(blocks)
;                  r4=rows r5=acts r6=out -> 0/-1
;
; Supported families: Q4_0 (5-word), Q4_1 (6), Q5_0 (6), Q5_1 (7), Q8_0 (9),
; Q4_K (36-word super-block), Q6_K (53-word padded slot).
; F32/F16/BF16 are rejected here; they use the plain element path, not a
; block conversion.  The tensor's view/abs range must be below 4 GiB for the
; current ngguf conversion.
;
; Scratch: 0x5500..0x5506 (above nmodel 0x5400, below ngguf 0x5800).

.include "nmodel.nas"
.include "ngguf.nas"

.equ NMG 0x5500

nmod_gemv_gguf:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NMG+0
  ST r2,r0,#NMG+1
  ST r3,r0,#NMG+2
  ST r4,r0,#NMG+3
  ST r5,r0,#NMG+4
  ST r6,r0,#NMG+5
  CMP r4,r0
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
  ST r1,r0,#NMG+6

  LD r1,r0,#NMG+0
  LD r2,r0,#NMG+1
  LD r3,r0,#NMG+2
  LD r5,r0,#NMG+6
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

  LD r5,r0,#NMG+6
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
  CALL @nq4_gemv
  JMP @nmg_done
nmg_q41:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  CALL @nq4_1_gemv
  JMP @nmg_done
nmg_q50:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  CALL @nq5_0_gemv
  JMP @nmg_done
nmg_q51:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  CALL @nq5_1_gemv
  JMP @nmg_done
nmg_q8:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  CALL @nq8_gemv
  JMP @nmg_done
nmg_q4k:
  LD r1,r0,#NMG+1
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  CALL @nq4k_gemv
  JMP @nmg_done
nmg_q6k:
  LD r1,r0,#NMG+1
  SHL r1,r1,2
  LD r2,r0,#NMG+3
  LD r3,r0,#NMG+4
  LD r4,r0,#NMG+5
  MOVI r5,212
  CALL @nq6k_gemv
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

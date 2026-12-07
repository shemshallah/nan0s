; nq_kernels.nas - reusable native-kernel setup for quantized LLM inference.
;
; The emitters are NaN code; they write A64 kernels into the code window and
; publish (code, byte length) pairs in the kernel table.  Any model plan can
; use the same table.
;
;   KTAB+0/1  Q4_0 x Q8_0 GEMV
;   KTAB+2/3  Q8_0 x Q8_0 GEMV
;   KTAB+4/5  Q8 activation quantizer
;   KTAB+6/7  Q8 row dequantizer
;   KTAB+8/9  Q4_1 x Q8_0 GEMV
;   KTAB+10   ready flag
;
; nq_ktab_init -> 0.  Idempotent; preserves r0=0/r13=1.
.include "../translate/a64_mv.nas"
.include "../translate/a64_q8.nas"
.include "../translate/a64_q41.nas"
.include "../translate/a64_attn.nas"
.include "../translate/a64_rms.nas"
.include "../translate/a64_swiglu.nas"
.include "../translate/a64_add.nas"
.equ SMOL_NATIVE_OK 1

nq_ktab_init:
  ST r15,r14,0
  ADD r14,r14,r13
  LA r1,#SMOL_NATIVE_OK
  CMP r1,r0
  JMP[EQ] @nqk_skip
  LA r6,#SMOL_KTAB
  LD r1,r6,10
  CMP r1,r0
  JMP[NE] @nqk_done
  MOVI r2,16
  SHL r2,r2,16
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_q4mv_gen
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,0
  ST r1,r6,1
  ADDI r2,r2,1024
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_q8mv_gen
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,2
  ST r1,r6,3
  ADDI r2,r2,1024
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_q8quant_gen
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,4
  ST r1,r6,5
  ADDI r2,r2,1024
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_q8deq
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,6
  ST r1,r6,7
  ADDI r2,r2,1024
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_q41mv_gen
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,8
  ST r1,r6,9
  ADDI r2,r2,1024
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_attn_gen
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,12
  ST r1,r6,13
  ADDI r2,r2,1024
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_rms_gen
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,14
  ST r1,r6,15
  ADDI r2,r2,1024
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_swiglu_gen
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,16
  ST r1,r6,17
  ADDI r2,r2,1024
  ST r2,r0,#SMOL_SCR+60
  CALL @a64_emit_add_gen
  LD r2,r0,#SMOL_SCR+60
  ST r2,r6,18
  ST r1,r6,19
  MOVI r1,1
  ST r1,r6,10
nqk_done:
  LA r1,#SMOL_NATIVE_OK
  CMP r1,r0
  JMP[EQ] @nqk_no_native
  LA r1,#SMOL_NATIVE
  MOVI r2,1
  ST r2,r1,0
nqk_no_native:
  MOVI r1,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET
nqk_skip:
  MOVI r1,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; a64_smol_native_fwd_test.nas - native-kernel full forward, token 1.
; Emits the four generic A64 kernels into code space, fills SMOL_KTAB, copies
; the native plan, and runs all 30 layers through the native Q4/Q8 path.
; The reference is T00000104 (token 260), same as the scalar/oracle path.
;
; Fixtures (dev transport only):
;   python3 tools/mk_native_arena.py GGUF --all tmp/a64smol_run/full_arena.bin \
;     --manifest tmp/a64smol_run/full_manifest.json \
;     --fallback tmp/a64smol_run/full_fallback.bin
;   python3 tools/mk_smol_plan.py tmp/a64smol_run/full_manifest.json \
;     src/tests/.a64_native_plan.nas   (rename the label to smol_native_plan_src)
;
;   A64_LOAD=".../full_arena.bin,0x50000000 .../full_fallback.bin,0x5A000000"
.org 0
JMP @main
.org 0x10000
.include "../lib/nmod_smol.nas"
.include "../translate/a64_mv.nas"
.include "../translate/a64_q8.nas"
main:
  MOVI r13,1
  MOVI r0,0
  MOVI r14,0x7000
  CALL @nobj_init
  ; plan
  MOVI r0,0
  MOVI r13,1
  LA r1,@smol_native_plan_src
  LA r2,#SMOL_PLAN
  MOVI r3,372
pc:
  LD r4,r1,0
  ST r4,r2,0
  ADD r1,r1,r13
  ADD r2,r2,r13
  SUB r3,r3,r13
  JMP[NE] @pc
  ; KTAB: Q4 GEMV, Q8 GEMV, Q8 quantizer, Q8 row dequant
  LA r6,#SMOL_KTAB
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
  ; forward
  MOVI r0,0
  MOVI r13,1
  MOVI r1,1
  LA r2,#SMOL_LOGITS
  CALL @smol_forward1
  CMP r1,r0
  JMP[LT] @fail
  ST r1,r0,0x6F60
  MOVI r1,84
  PUTC r1
  LD r1,r0,0x6F60
  CALL @puthex
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT
puthex:
  MOVI r2,8
  ADD r3,r1,r0
ph_l:
  SHR r4,r3,28
  MOVI r5,15
  BOOL.8 r4,r4,r5
  MOVI r5,10
  CMP r4,r5
  JMP[LT] @ph_d
  ADDI r4,r4,55
  JMP @ph_p
ph_d:
  ADDI r4,r4,48
ph_p:
  PUTC r4
  SHL r3,r3,4
  SUB r2,r2,r13
  CMP r2,r0
  JMP[NE] @ph_l
  RET
.org 0x18000
.include ".a64_native_plan.nas"

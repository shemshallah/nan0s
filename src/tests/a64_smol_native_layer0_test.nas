; a64_smol_native_layer0_test.nas - native-kernel layer 0 exactness check.
; Emits the four generic A64 kernels into code space, fills SMOL_KTAB, copies
; the native plan, and runs layer 0 through the native Q4/Q8 path.
; Expected from SMOL_Q8=1 nmod_smol_oracle.c:
;   G 3DC55604 3E89283F BE450AA5 BCE8AC10
;   M 40AE8125 3C2F7B80 C1310388 BFFACF92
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
  ; layer 0: embed, GQA, print G, MLP, print M
  MOVI r0,0
  MOVI r13,1
  MOVI r1,1
  CALL @smol_embed_row
  CMP r1,r0
  JMP[NE] @fail
  MOVI r0,0
  MOVI r13,1
  MOVI r1,0
  CALL @smol_gqa_step
  CMP r1,r0
  JMP[NE] @fail
  MOVI r2,71
  PUTC r2
  MOVI r11,0
prg:
  LA r1,#SMOL_X
  ADD r1,r1,r11
  LD r1,r1,0
  CALL @puthex
  MOVI r2,32
  PUTC r2
  ADD r11,r11,r13
  MOVI r2,4
  CMP r11,r2
  JMP[NE] @prg
  MOVI r2,10
  PUTC r2
  MOVI r0,0
  MOVI r13,1
  MOVI r1,0
  CALL @smol_mlp_step
  CMP r1,r0
  JMP[NE] @fail
  MOVI r2,77
  PUTC r2
  MOVI r11,0
prm:
  LA r1,#SMOL_X
  ADD r1,r1,r11
  LD r1,r1,0
  CALL @puthex
  MOVI r2,32
  PUTC r2
  ADD r11,r11,r13
  MOVI r2,4
  CMP r11,r2
  JMP[NE] @prm
  MOVI r2,10
  PUTC r2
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

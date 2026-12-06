; a64_smol_fwd_test.nas - prebuilt-plan full 30-layer A64 forward, token 1.
; The relocated plan is copied from 0x18000 into SMOL_PLAN; the arena and
; staging images are preloaded by the runner.  Prints T<token>; the reference
; is T00000104 (token 260) from nmod_smol_oracle.c.
;
; Fixtures (dev transport only):
;   python3 tools/mk_smol_stage.py GGUF tmp/smol/stage.img
;   source tools/a64_smol_env.sh, run nmod_smol_load_test.nas on nan_cli with
;   --disk model.pad, dump payloads at 0x08000000:98533376 and
;   0x0DE00000:1488, then expand each 4-byte payload to a 64-bit guest word
;   (payload << 16) as tmp/smol/a64_scalar_arena.img and the plan include.
;
;   A64_LOAD="tmp/smol/stage.img,0x49000000 tmp/smol/a64_scalar_arena.img,0x54000000"
.org 0
JMP @main
.org 0x10000
.include "../lib/nmod_smol.nas"
main:
  MOVI r13,1
  MOVI r0,0
  MOVI r14,0x7000
  CALL @nobj_init
  MOVI r0,0
  MOVI r13,1
  LA r1,@smol_plan_src
  LA r2,#SMOL_PLAN
  MOVI r3,372
pc:
  LD r4,r1,0
  ST r4,r2,0
  ADD r1,r1,r13
  ADD r2,r2,r13
  SUB r3,r3,r13
  JMP[NE] @pc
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
.include ".a64_layer_plan.nas"

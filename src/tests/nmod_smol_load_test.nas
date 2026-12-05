; nmod_smol_load_test.nas - native ATA -> GGUF -> converted tensor plan.
;
; The model is supplied through nan_cli --disk.  This test performs the whole
; load in NaN: ATA PIO sectors, ngguf parse, 272-record walk, per-tensor
; conversion.  Prints O when the plan is complete for all 30 layers.
.org 0
JMP @main

.org 0x10000
.include "../lib/nmod_smol.nas"

main:
  MOVI r13,1
  MOVI r14,0x7000
  CALL @nobj_init
  LA r1,#SMOL_SECTORS
  LA r2,#SMOL_STAGE_W
  CALL @smol_load
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

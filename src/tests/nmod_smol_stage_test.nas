; nmod_smol_stage_test.nas - load SmolLM2 natively, then stop after the
; embedding (SMOL_STOP=0) or after N layers (SMOL_STOP=N).
; Prints O on success, F on failure.  X is left at SMOL_X for --dump-bytes.
.org 0
JMP @main

.equ SMOL_STOP 0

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

  MOVI r1,1
  CALL @smol_embed_row
  CMP r1,r0
  JMP[NE] @fail

  MOVI r1,#SMOL_STOP
  CMP r1,r0
  JMP[EQ] @done
  MOVI r2,1
  CMP r1,r2
  JMP[EQ] @gqa_mode
  MOVI r1,0
  CALL @smol_layer_step
  JMP @chk
gqa_mode:
  MOVI r1,0
  CALL @smol_gqa_step
chk:
  CMP r1,r0
  JMP[NE] @fail
done:
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

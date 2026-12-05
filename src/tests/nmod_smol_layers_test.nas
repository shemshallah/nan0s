; nmod_smol_layers_test.nas - run all 30 native layers, saving x after each.
; Dump area: word 0x03F20000, layer*576 floats.  Prints O on success.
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
  MOVI r1,1
  CALL @smol_embed_row
  CMP r1,r0
  JMP[NE] @fail

  ST r0,r0,#SMOL_SCR+50
lay:
  LD r1,r0,#SMOL_SCR+50
  MOVI r2,30
  CMP r1,r2
  JMP[GE] @done
  CALL @smol_layer_step
  CMP r1,r0
  JMP[NE] @fail

  ; save x[576] at dump + layer*576
  LD r3,r0,#SMOL_SCR+50
  MOVI r4,576
  MUL r3,r3,r4
  LA r4,0x03F20000
  ADD r3,r4,r3
  LA r4,#SMOL_X
  MOVI r5,576
cp:
  LD r6,r4,0
  ST r6,r3,0
  ADD r3,r3,r13
  ADD r4,r4,r13
  SUB r5,r5,r13
  CMP r5,r0
  JMP[NE] @cp

  LD r1,r0,#SMOL_SCR+50
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+50
  JMP @lay
done:
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

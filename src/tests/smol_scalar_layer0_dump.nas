; smol_scalar_layer0_dump.nas - stop after scalar layer 0 for x dump.
.org 0
JMP @main
.org 0x10000
.include "../lib/nmod_smol.nas"
main:
  MOVI r13,1
  MOVI r0,0
  MOVI r14,0x7000
  CALL @nobj_init
  LA r1,#SMOL_SECTORS
  LA r2,#SMOL_STAGE_W
  CALL @smol_load
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@smol_rope_table
  LA r2,#SMOL_ROPETAB
  MOVI r3,16384
rc:
  LD r4,r1,0
  ST r4,r2,0
  ADD r1,r1,r13
  ADD r2,r2,r13
  SUB r3,r3,r13
  JMP[NE] @rc
  MOVI r1,1
  CALL @smol_embed_row
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,0
  CALL @smol_layer_step
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT
.org 0x20000
.include ".a64_rope256.nas"

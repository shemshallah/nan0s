; smol_shell_test.nas - native NaN shell-style SmolLM chat demo.
; Loads the GGUF through ATA, prints a nanix-style prompt, encodes the
; question, generates, and detokenizes to the serial console.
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
  LA r1,@banner
  CALL @puts
  LA r1,@prompt
  MOVI r2,23
  LA r3,@promptids
  CALL @ntok_encode
  CMP r1,r0
  JMP[LE] @fail
  ST r1,r0,#SMOL_SCR+160
  LA r1,@promptids
  LD r2,r0,#SMOL_SCR+160
  MOVI r3,4
  LA r4,@genout
  CALL @smol_generate_prompt
  CMP r1,r0
  JMP[LT] @fail
  MOVI r5,0
  ST r5,r0,#SMOL_SCR+40
dt:
  LD r5,r0,#SMOL_SCR+40
  MOVI r2,4
  CMP r5,r2
  JMP[GE] @done
  LA r6,@genout
  ADD r6,r6,r5
  LD r1,r6,0
  CALL @ntok_detok
  LD r5,r0,#SMOL_SCR+40
  ADD r5,r5,r13
  ST r5,r0,#SMOL_SCR+40
  JMP @dt
done:
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT
puts:
  SHL r1,r1,2
  MOVI r2,0
puts_l:
  ADD r3,r1,r2
  LDB r3,r3,0
  CMP r3,r0
  JMP[EQ] @puts_d
  PUTC r3
  ADD r2,r2,r13
  JMP @puts_l
puts_d:
  RET
banner:
.str "nanix> smol \"The capital of France is\"\n"
.org 0x20000
prompt:
 .word 0x20656854,0x69706163,0x206C6174,0x4620666F,0x636E6172,0x73692065
promptids:
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0
genout:
 .word 0,0,0,0,0,0
.include ".a64_rope256.nas"

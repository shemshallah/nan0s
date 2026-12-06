; a64_smol_tok_test.nas - GGUF metadata parse + NaN detokenizer.
; Stage the GGUF in guest byte space; parse metadata; build the vocab offset
; table; decode the greedy generation tokens.
.org 0
JMP @main
.org 0x10000
.include "../lib/nmod_smol.nas"
main:
  MOVI r13,1
  MOVI r0,0
  MOVI r14,0x7000
  CALL @nobj_init
  CALL @smol_parse
  CMP r1,r0
  JMP[NE] @fail
  CALL @smol_tok_init
  CMP r1,r0
  JMP[NE] @fail
  LA r6,@tokens
  ST r6,r0,#SMOL_SCR+40
  MOVI r7,6
  ST r7,r0,#SMOL_SCR+41
dt:
  LD r7,r0,#SMOL_SCR+41
  CMP r7,r0
  JMP[EQ] @done
  LD r6,r0,#SMOL_SCR+40
  LD r1,r6,0
  CALL @ntok_detok
  CMP r1,r0
  JMP[NE] @fail
  LD r6,r0,#SMOL_SCR+40
  ADD r6,r6,r13
  ST r6,r0,#SMOL_SCR+40
  LD r7,r0,#SMOL_SCR+41
  SUB r7,r7,r13
  ST r7,r0,#SMOL_SCR+41
  JMP @dt
done:
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT
tokens:
 .word 1,28,284,260,550,827

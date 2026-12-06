; a64_smol_text_test.nas - end-to-end prompt-in/text-out demo.
; Encode an ASCII prompt with the native BPE encoder, prefill the prompt,
; run the native greedy generator, and detokenize the generated ids.
.org 0
JMP @main
.org 0x10000
.include "../lib/nmod_smol.nas"
main:
  MOVI r13,1
  MOVI r0,0
  MOVI r14,0x7000
  CALL @nobj_init
  ; tokenizer metadata + vocab offset table from the staged GGUF prefix
  CALL @smol_parse
  CMP r1,r0
  JMP[NE] @fail
  CALL @smol_tok_init
  CMP r1,r0
  JMP[NE] @fail
  ; native plan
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
  CALL @nq_ktab_init
  ; copy the RoPE table to SMOL_ROPETAB
  LA r1,@smol_rope_table
  LA r2,#SMOL_ROPETAB
  MOVI r3,512
rc:
  LD r4,r1,0
  ST r4,r2,0
  ADD r1,r1,r13
  ADD r2,r2,r13
  SUB r3,r3,r13
  JMP[NE] @rc
  ; encoder tables
  CALL @ntok_vocab_init
  CMP r1,r0
  JMP[NE] @fail
  CALL @ntok_merge_init
  CMP r1,r0
  JMP[NE] @fail
  CALL @ntok_byte_init
  CMP r1,r0
  JMP[NE] @fail
  CALL @ntok_special_init
  CMP r1,r0
  JMP[NE] @fail
  ; encode the chat prompt and generate a continuation
  MOVI r0,0
  MOVI r13,1
  LA r1,@prompt
  MOVI r2,23
  LA r3,@promptids
  CALL @ntok_encode
  CMP r1,r0
  JMP[LE] @fail
  ST r1,r0,#SMOL_SCR+160
  LA r1,@promptids
  LD r2,r0,#SMOL_SCR+160
  MOVI r3,6
  LA r4,@genout
  CALL @smol_generate_prompt
  CMP r1,r0
  JMP[LT] @fail
  ; detokenize the generated ids
  MOVI r11,0
  ST r11,r0,#SMOL_SCR+40
dt:
  LD r11,r0,#SMOL_SCR+40
  MOVI r2,6
  CMP r11,r2
  JMP[GE] @done
  LA r2,@genout
  ADD r2,r2,r11
  LD r1,r2,0
  CALL @ntok_detok
  CMP r1,r0
  JMP[NE] @fail
  LD r11,r0,#SMOL_SCR+40
  ADD r11,r11,r13
  ST r11,r0,#SMOL_SCR+40
  JMP @dt
done:
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT
.org 0x1A000
.include ".a64_native_plan.nas"
.org 0x1E000
genout:
 .word 0,0,0,0,0,0
.include ".a64_rope8.nas"
.org 0x1E300
prompt:
 .word 0x20656854,0x69706163,0x206C6174,0x4620666F,0x636E6172,0x73692065
promptids:
 .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
 .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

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
  MOVI r3,16384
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
  MOVI r2,178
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
.include ".a64_rope256.nas"
.org 0x22200
prompt:
 .word 0x6D697C3C,0x6174735F,0x3E7C7472,0x74737973,0x590A6D65,0x6120756F
 .word 0x61206572,0x6C656820,0x6C756670,0x20494120,0x69737361,0x6E617473
 .word 0x616E2074,0x2064656D,0x6C6F6D53,0x202C4D4C,0x69617274,0x2064656E
 .word 0x48207962,0x69676775,0x4620676E,0x3C656361,0x5F6D697C,0x7C646E65
 .word 0x7C3C0A3E,0x735F6D69,0x74726174,0x73753E7C,0x570A7265,0x20746168
 .word 0x74207369,0x63206568,0x74697061,0x6F206C61,0x72462066,0x65636E61
 .word 0x697C3C3F,0x6E655F6D,0x0A3E7C64,0x6D697C3C,0x6174735F,0x3E7C7472
 .word 0x69737361,0x6E617473,0x00000A74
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

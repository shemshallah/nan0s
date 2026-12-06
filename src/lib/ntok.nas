; ntok.nas - NaN detokenizer for the GGUF GPT-2 byte-level vocab.
;
; The GGUF metadata scan stores the token strings array offset/count and
; smol_tok_init builds a table of string offsets (SMOL_TOKTAB).  A token
; string is a UTF-8 encoding of GPT-2 byte-to-unicode codepoints; decoding
; reverses that map and emits the original bytes.
;
; API: ntok_detok r1=token id -> 0/-1.  Bytes go to the UART.
.include "nmodel.nas"
.include "ntok_enc.nas"

ntok_detok:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r9,r0,#SMOL_TOKENS_N
  CMP r1,r9
  JMP[GE] @nt_bad
  CMP r1,r0
  JMP[LT] @nt_bad
  LA r10,#SMOL_TOKTAB
  ADD r10,r10,r1
  LD r8,r10,0
  LD r12,r10,1
  SUB r12,r12,r8
  SUB r2,r9,r13
  CMP r1,r2
  JMP[EQ] @nt_last
  MOVI r2,8
  SUB r12,r12,r2
nt_last:
  ST r8,r0,#NGX_OFF
  MOVI r2,0
  ST r2,r0,#NGX_OFF+1
  ST r0,r0,#NGX_ERR
  MOVI r11,0
nt_l:
  CMP r11,r12
  JMP[GE] @nt_ok
  LD r1,r0,#NGX_OFF
  LD r2,r0,#NGX_OFF+1
  CALL @ng_u8
  ADD r6,r1,r0
  CALL @ng_inc8
  MOVI r2,0x80
  CMP r6,r2
  JMP[GE] @nt_2
  ADD r3,r6,r0
  ADD r11,r11,r13
  JMP @nt_emit
nt_2:
  LD r1,r0,#NGX_OFF
  LD r2,r0,#NGX_OFF+1
  CALL @ng_u8
  ADD r4,r1,r0
  CALL @ng_inc8
  MOVI r2,0x1F
  BOOL.8 r3,r6,r2
  SHL r3,r3,6
  MOVI r2,0x3F
  BOOL.8 r4,r4,r2
  BOOL.14 r3,r3,r4
  ADD r11,r11,r13
  ADD r11,r11,r13
  JMP @nt_emit
nt_emit:
  MOVI r2,256
  CMP r3,r2
  JMP[LT] @nt_small
  SUB r3,r3,r2
  MOVI r2,33
  CMP r3,r2
  JMP[LT] @nt_idx_small
  SUB r3,r3,r2
  MOVI r2,34
  CMP r3,r2
  JMP[LT] @nt_idx_mid
  MOVI r1,173
  JMP @nt_put
nt_idx_mid:
  MOVI r2,127
  ADD r1,r3,r2
  JMP @nt_put
nt_idx_small:
  ADD r1,r3,r0
  JMP @nt_put
nt_small:
  ADD r1,r3,r0
nt_put:
  PUTC r1
  JMP @nt_l
nt_ok:
  MOVI r1,0
  JMP @nt_out
nt_bad:
  LA r1,0xFFFFFFFF
nt_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

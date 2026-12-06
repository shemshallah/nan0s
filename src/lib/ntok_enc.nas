; ntok_enc.nas - NaN GPT-2 byte-level BPE encoder tables.
;
; The GGUF tokenizer.ggml.tokens array is a list of length-prefixed UTF-8
; strings in the storage byte space.  smol_tok_init builds SMOL_TOKTAB with
; the string data offsets.  This file adds:
;   - a vocab string -> id hash table (SMOL_VOCABH)
;   - a merge (idA,idB) -> (rank,idAB) hash table (SMOL_MERGEH)
;   - the byte -> single-byte-token-id map (SMOL_BYTEID)
;   - a byte-level BPE driver for one pre-token.
;
; All strings here are the GPT-2 unicode representation stored in the GGUF;
; a raw text byte b is represented by the single-character string for the
; GPT-2 byte-to-unicode map.
.include "ngguf.nas"

; scratch (above the ngguf scratch at 0x5800)
.equ NT_BA     0x5A00
.equ NT_GPTR   0x5A01
.equ NT_GLEN   0x5A02
.equ NT_ID     0x5A03
.equ NT_OFF    0x5A04
.equ NT_LEN    0x5A05
.equ NT_I      0x5A06
.equ NT_H      0x5A07
.equ NT_SLOT   0x5A08
.equ NT_TOFF   0x5A09
.equ NT_TLEN   0x5A0A
.equ NT_TMP    0x5A0B
.equ NT_RANK   0x5A0C
.equ NT_AID    0x5A0D
.equ NT_BID    0x5A0E
.equ NT_CID    0x5A0F
.equ NT_SOFF   0x5A10
.equ NT_MOFF   0x5A11
.equ NT_MLEN   0x5A12
.equ NT_MPOS   0x5A13
.equ NT_OPTR   0x5A14
.equ NT_J      0x5A15
.equ NT_BESTI  0x5A16
.equ NT_BESTJ  0x5A17
.equ NT_BESTID 0x5A18
.equ NT_BESTR  0x5A19
.equ NT_N      0x5A1A
.equ NT_ENC_I  0x5A1B
.equ NT_ENC_OC 0x5A1C
.equ NT_ENC_ML 0x5A1D
.equ NT_ENC_G  0x5A1E
.equ NT_ENC_L  0x5A1F
.equ NT_ENC_O  0x5A20
.equ NT_START  0x5A21
.equ NT_CLASS  0x5A22
.equ NT_SPOFF  0x5A23
.equ NT_SPLEN  0x5A24
.equ NT_SPID   0x5A25
.equ NT_SPTEXT 0x5A26

.equ NTV_SIZE  65536
.equ NTM_SIZE  131072

; ---------------------------------------------------------------------------
; ntok_fnv_guest r1=ptr(word) r2=len -> r1=FNV-1a 32
ntok_fnv_guest:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_GPTR
  ST r2,r0,#NT_GLEN
  SHL r1,r1,2
  ST r1,r0,#NT_BA
  LA r9,0x811C9DC5
  MOVI r7,0
nfg_l:
  LD r8,r0,#NT_GLEN
  CMP r7,r8
  JMP[GE] @nfg_d
  LD r1,r0,#NT_BA
  ADD r1,r1,r7
  LDB r2,r1,0
  BOOL.6 r9,r9,r2
  MOVI r6,0x0193
  MOVHI r6,0x0100
  MUL r9,r9,r6
  ADD r7,r7,r13
  JMP @nfg_l
nfg_d:
  ADD r1,r9,r0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_fnv_storage r1=off r2=len -> r1=FNV-1a 32
ntok_fnv_storage:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NGX_OFF
  MOVI r3,0
  ST r3,r0,#NGX_OFF+1
  ST r0,r0,#NGX_ERR
  ST r2,r0,#NT_GLEN
  LA r9,0x811C9DC5
  MOVI r7,0
nfs_l:
  LD r8,r0,#NT_GLEN
  CMP r7,r8
  JMP[GE] @nfs_d
  LD r1,r0,#NGX_OFF
  LD r2,r0,#NGX_OFF+1
  CALL @ng_u8
  BOOL.6 r9,r9,r1
  MOVI r6,0x0193
  MOVHI r6,0x0100
  MUL r9,r9,r6
  CALL @ng_inc8
  ADD r7,r7,r13
  JMP @nfs_l
nfs_d:
  ADD r1,r9,r0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_streq_guest_storage r1=gptr(word) r2=glen r3=soff r4=slen -> 1/0
ntok_streq_guest_storage:
  ST r15,r14,0
  ADD r14,r14,r13
  CMP r2,r4
  JMP[NE] @nse_no
  ST r2,r0,#NT_GLEN
  SHL r1,r1,2
  ST r1,r0,#NT_BA
  ST r3,r0,#NGX_OFF
  MOVI r5,0
  ST r5,r0,#NGX_OFF+1
  ST r0,r0,#NGX_ERR
  MOVI r7,0
nse_l:
  LD r8,r0,#NT_GLEN
  CMP r7,r8
  JMP[GE] @nse_yes
  LD r1,r0,#NT_BA
  ADD r1,r1,r7
  LDB r9,r1,0
  LD r1,r0,#NGX_OFF
  LD r2,r0,#NGX_OFF+1
  CALL @ng_u8
  CMP r9,r1
  JMP[NE] @nse_no
  CALL @ng_inc8
  ADD r7,r7,r13
  JMP @nse_l
nse_yes:
  MOVI r1,1
  JMP @nse_out
nse_no:
  MOVI r1,0
nse_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_vocab_lookup_guest r1=gptr(word) r2=len -> r1=id or -1
ntok_vocab_lookup_guest:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_GPTR
  ST r2,r0,#NT_GLEN
  CALL @ntok_fnv_guest
  MOVI r2,0xFFFF
  BOOL.8 r10,r1,r2
  ST r10,r0,#NT_SLOT
nvl_l:
  LD r10,r0,#NT_SLOT
  LA r3,#SMOL_VOCABH
  ADD r3,r3,r10
  LD r4,r3,0
  CMP r4,r0
  JMP[EQ] @nvl_no
  SUB r11,r4,r13
  ST r11,r0,#NT_ID
  LA r3,#SMOL_TOKTAB
  ADD r3,r3,r11
  LD r5,r3,0
  ST r5,r0,#NT_TOFF
  LD r6,r3,1
  SUB r6,r6,r5
  LD r9,r0,#SMOL_TOKENS_N
  SUB r7,r9,r13
  CMP r11,r7
  JMP[EQ] @nvl_last
  MOVI r7,8
  SUB r6,r6,r7
nvl_last:
  ST r6,r0,#NT_TLEN
  LD r1,r0,#NT_GLEN
  CMP r1,r6
  JMP[NE] @nvl_next
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_GLEN
  LD r3,r0,#NT_TOFF
  LD r4,r0,#NT_TLEN
  CALL @ntok_streq_guest_storage
  CMP r1,r0
  JMP[NE] @nvl_found
nvl_next:
  LD r10,r0,#NT_SLOT
  ADDI r10,r10,1
  MOVI r2,0xFFFF
  BOOL.8 r10,r10,r2
  ST r10,r0,#NT_SLOT
  JMP @nvl_l
nvl_found:
  LD r1,r0,#NT_ID
  JMP @nvl_out
nvl_no:
  LA r1,0xFFFFFFFF
nvl_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_vocab_init -> 0/-1.  Build SMOL_VOCABH from SMOL_TOKTAB.
ntok_vocab_init:
  ST r15,r14,0
  ADD r14,r14,r13
  LA r1,#SMOL_VOCABH
  LA r2,#NTV_SIZE
nvi_z:
  CMP r2,r0
  JMP[EQ] @nvi_zd
  ST r0,r1,0
  ADD r1,r1,r13
  SUB r2,r2,r13
  JMP @nvi_z
nvi_zd:
  MOVI r1,0
  ST r1,r0,#NT_ID
nvi_l:
  LD r10,r0,#NT_ID
  LD r9,r0,#SMOL_TOKENS_N
  CMP r10,r9
  JMP[GE] @nvi_d
  LA r3,#SMOL_TOKTAB
  ADD r3,r3,r10
  LD r4,r3,0
  ST r4,r0,#NT_TOFF
  LD r5,r3,1
  SUB r5,r5,r4
  SUB r7,r9,r13
  CMP r10,r7
  JMP[EQ] @nvi_last
  MOVI r7,8
  SUB r5,r5,r7
nvi_last:
  ST r5,r0,#NT_TLEN
  LD r1,r0,#NT_TOFF
  LD r2,r0,#NT_TLEN
  CALL @ntok_fnv_storage
  MOVI r2,0xFFFF
  BOOL.8 r3,r1,r2
  ST r3,r0,#NT_SLOT
nvi_probe:
  LD r3,r0,#NT_SLOT
  LA r4,#SMOL_VOCABH
  ADD r4,r4,r3
  LD r5,r4,0
  CMP r5,r0
  JMP[EQ] @nvi_put
  ADDI r3,r3,1
  MOVI r2,0xFFFF
  BOOL.8 r3,r3,r2
  ST r3,r0,#NT_SLOT
  JMP @nvi_probe
nvi_put:
  LD r1,r0,#NT_ID
  ADD r1,r1,r13
  ST r1,r4,0
  LD r1,r0,#NT_ID
  ADD r1,r1,r13
  ST r1,r0,#NT_ID
  JMP @nvi_l
nvi_d:
  MOVI r1,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_byte_eq_storage r1=off1 r2=off2 -> 1/0
ntok_byte_eq_storage:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r2,r0,#NT_TMP
  MOVI r2,0
  CALL @ng_u8
  ST r1,r0,#NT_H
  LD r1,r0,#NT_TMP
  MOVI r2,0
  CALL @ng_u8
  LD r3,r0,#NT_H
  CMP r1,r3
  JMP[NE] @nbe_no
  MOVI r1,1
  JMP @nbe_out
nbe_no:
  MOVI r1,0
nbe_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_streq_storage2 r1=offA r2=lenA r3=offB r4=lenB r5=soff r6=slen -> 1/0
ntok_streq_storage2:
  ST r15,r14,0
  ADD r14,r14,r13
  ADD r7,r2,r4
  CMP r7,r6
  JMP[NE] @ns2_no
  ST r1,r0,#NT_OFF
  ST r2,r0,#NT_LEN
  ST r3,r0,#NT_TOFF
  ST r4,r0,#NT_TLEN
  ST r5,r0,#NT_SOFF
  MOVI r7,0
ns2_a:
  LD r8,r0,#NT_LEN
  CMP r7,r8
  JMP[GE] @ns2_b
  LD r1,r0,#NT_OFF
  ADD r1,r1,r7
  LD r2,r0,#NT_SOFF
  ADD r2,r2,r7
  CALL @ntok_byte_eq_storage
  CMP r1,r0
  JMP[EQ] @ns2_no
  ADD r7,r7,r13
  JMP @ns2_a
ns2_b:
  MOVI r7,0
ns2_bl:
  LD r8,r0,#NT_TLEN
  CMP r7,r8
  JMP[GE] @ns2_yes
  LD r1,r0,#NT_TOFF
  ADD r1,r1,r7
  LD r2,r0,#NT_SOFF
  LD r3,r0,#NT_LEN
  ADD r2,r2,r3
  ADD r2,r2,r7
  CALL @ntok_byte_eq_storage
  CMP r1,r0
  JMP[EQ] @ns2_no
  ADD r7,r7,r13
  JMP @ns2_bl
ns2_yes:
  MOVI r1,1
  JMP @ns2_out
ns2_no:
  MOVI r1,0
ns2_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_fnv_storage2 r1=offA r2=lenA r3=offB r4=lenB -> hash
ntok_fnv_storage2:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_OFF
  ST r2,r0,#NT_LEN
  ST r3,r0,#NT_TOFF
  ST r4,r0,#NT_TLEN
  LA r9,0x811C9DC5
  MOVI r7,0
fs2_a:
  LD r8,r0,#NT_LEN
  CMP r7,r8
  JMP[GE] @fs2_b
  LD r1,r0,#NT_OFF
  ADD r1,r1,r7
  MOVI r2,0
  CALL @ng_u8
  BOOL.6 r9,r9,r1
  MOVI r6,0x0193
  MOVHI r6,0x0100
  MUL r9,r9,r6
  ADD r7,r7,r13
  JMP @fs2_a
fs2_b:
  MOVI r7,0
fs2_bl:
  LD r8,r0,#NT_TLEN
  CMP r7,r8
  JMP[GE] @fs2_d
  LD r1,r0,#NT_TOFF
  ADD r1,r1,r7
  MOVI r2,0
  CALL @ng_u8
  BOOL.6 r9,r9,r1
  MOVI r6,0x0193
  MOVHI r6,0x0100
  MUL r9,r9,r6
  ADD r7,r7,r13
  JMP @fs2_bl
fs2_d:
  ADD r1,r9,r0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_vocab_lookup_storage r1=off r2=len -> id/-1
ntok_vocab_lookup_storage:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_OFF
  ST r2,r0,#NT_LEN
  CALL @ntok_fnv_storage
  MOVI r2,0xFFFF
  BOOL.8 r10,r1,r2
  ST r10,r0,#NT_SLOT
nvs_l:
  LD r10,r0,#NT_SLOT
  LA r3,#SMOL_VOCABH
  ADD r3,r3,r10
  LD r4,r3,0
  CMP r4,r0
  JMP[EQ] @nvs_no
  SUB r11,r4,r13
  ST r11,r0,#NT_ID
  LA r3,#SMOL_TOKTAB
  ADD r3,r3,r11
  LD r5,r3,0
  ST r5,r0,#NT_TOFF
  LD r6,r3,1
  SUB r6,r6,r5
  LD r9,r0,#SMOL_TOKENS_N
  SUB r7,r9,r13
  CMP r11,r7
  JMP[EQ] @nvs_last
  MOVI r7,8
  SUB r6,r6,r7
nvs_last:
  ST r6,r0,#NT_TLEN
  LD r1,r0,#NT_LEN
  CMP r1,r6
  JMP[NE] @nvs_next
  LD r1,r0,#NT_OFF
  LD r2,r0,#NT_LEN
  MOVI r3,0
  MOVI r4,0
  LD r5,r0,#NT_TOFF
  LD r6,r0,#NT_TLEN
  CALL @ntok_streq_storage2
  CMP r1,r0
  JMP[NE] @nvs_found
nvs_next:
  LD r10,r0,#NT_SLOT
  ADDI r10,r10,1
  MOVI r2,0xFFFF
  BOOL.8 r10,r10,r2
  ST r10,r0,#NT_SLOT
  JMP @nvs_l
nvs_found:
  LD r1,r0,#NT_ID
  JMP @nvs_out
nvs_no:
  LA r1,0xFFFFFFFF
nvs_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_vocab_lookup_storage2 r1=offA r2=lenA r3=offB r4=lenB -> id/-1
ntok_vocab_lookup_storage2:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_OFF
  ST r2,r0,#NT_LEN
  ST r3,r0,#NT_TOFF
  ST r4,r0,#NT_TLEN
  CALL @ntok_fnv_storage2
  MOVI r2,0xFFFF
  BOOL.8 r10,r1,r2
  ST r10,r0,#NT_SLOT
nvs2_l:
  LD r10,r0,#NT_SLOT
  LA r3,#SMOL_VOCABH
  ADD r3,r3,r10
  LD r4,r3,0
  CMP r4,r0
  JMP[EQ] @nvs2_no
  SUB r11,r4,r13
  ST r11,r0,#NT_ID
  LA r3,#SMOL_TOKTAB
  ADD r3,r3,r11
  LD r5,r3,0
  ST r5,r0,#NT_H
  LD r6,r3,1
  SUB r6,r6,r5
  LD r9,r0,#SMOL_TOKENS_N
  SUB r7,r9,r13
  CMP r11,r7
  JMP[EQ] @nvs2_last
  MOVI r7,8
  SUB r6,r6,r7
nvs2_last:
  LD r7,r0,#NT_LEN
  LD r8,r0,#NT_TLEN
  ADD r7,r7,r8
  CMP r7,r6
  JMP[NE] @nvs2_next
  LD r1,r0,#NT_OFF
  LD r2,r0,#NT_LEN
  LD r3,r0,#NT_TOFF
  LD r4,r0,#NT_TLEN
  LD r5,r0,#NT_H
  ADD r6,r7,r0
  CALL @ntok_streq_storage2
  CMP r1,r0
  JMP[NE] @nvs2_found
nvs2_next:
  LD r10,r0,#NT_SLOT
  ADDI r10,r10,1
  MOVI r2,0xFFFF
  BOOL.8 r10,r10,r2
  ST r10,r0,#NT_SLOT
  JMP @nvs2_l
nvs2_found:
  LD r1,r0,#NT_ID
  JMP @nvs2_out
nvs2_no:
  LA r1,0xFFFFFFFF
nvs2_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_merge_hash r1=idA r2=idB -> r1=hash (17-bit mask)
ntok_merge_hash:
  SHL r1,r1,16
  BOOL.14 r1,r1,r2
  MOVI r2,0x79B1
  MOVHI r2,0x9E37
  MUL r1,r1,r2
  SHR r2,r1,16
  BOOL.6 r1,r1,r2
  LA r2,0x1FFFF
  BOOL.8 r1,r1,r2
  RET

; ---------------------------------------------------------------------------
; ntok_merge_lookup r1=idA r2=idB -> (rank<<16)|idAB, or -1
ntok_merge_lookup:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_AID
  ST r2,r0,#NT_BID
  MOVI r10,0
nml_l:
  LD r9,r0,#SMOL_MERGES_N
  CMP r10,r9
  JMP[GE] @nml_no
  MOVI r4,3
  MUL r5,r10,r4
  LA r6,#SMOL_MERGELIST
  ADD r6,r6,r5
  LD r7,r6,0
  LD r8,r0,#NT_AID
  CMP r7,r8
  JMP[NE] @nml_next
  LD r7,r6,1
  LD r8,r0,#NT_BID
  CMP r7,r8
  JMP[NE] @nml_next
  LD r1,r6,2
  SHL r2,r10,16
  BOOL.14 r1,r2,r1
  JMP @nml_out
nml_next:
  ADD r10,r10,r13
  JMP @nml_l
nml_no:
  LA r1,0xFFFFFFFF
nml_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_merge_init -> 0/-1.  Walk SMOL_MERGES_OFF and fill SMOL_MERGEH.
ntok_merge_init:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r1,r0,#SMOL_MERGES_OFF
  ST r1,r0,#NGX_OFF
  MOVI r1,0
  ST r1,r0,#NGX_OFF+1
  ST r0,r0,#NGX_ERR
  MOVI r1,0
  ST r1,r0,#NT_RANK
nmi_l:
  LD r10,r0,#NT_RANK
  LD r9,r0,#SMOL_MERGES_N
  CMP r10,r9
  JMP[GE] @nmi_d
  LD r1,r0,#NGX_OFF
  LD r2,r0,#NGX_OFF+1
  CALL @ng_u64
  ST r1,r0,#NT_MLEN
  LD r1,r0,#NGX_OFF
  ST r1,r0,#NT_MOFF
  LD r1,r0,#NT_MLEN
  MOVI r2,0
  CALL @ng_skip
  MOVI r7,0
nmi_sp:
  LD r8,r0,#NT_MLEN
  CMP r7,r8
  JMP[GE] @nmi_bad
  LD r1,r0,#NT_MOFF
  ADD r1,r1,r7
  MOVI r2,0
  CALL @ng_u8
  MOVI r2,0x20
  CMP r1,r2
  JMP[EQ] @nmi_have
  ADD r7,r7,r13
  JMP @nmi_sp
nmi_have:
  ST r7,r0,#NT_MPOS
  ; A id
  LD r1,r0,#NT_MOFF
  ADD r2,r7,r0
  CALL @ntok_vocab_lookup_storage
  CMP r1,r0
  JMP[LT] @nmi_bad
  ST r1,r0,#NT_AID
  ; B id
  LD r1,r0,#NT_MOFF
  LD r3,r0,#NT_MPOS
  ADD r1,r1,r3
  ADDI r1,r1,1
  LD r2,r0,#NT_MLEN
  SUB r2,r2,r3
  SUB r2,r2,r13
  CALL @ntok_vocab_lookup_storage
  CMP r1,r0
  JMP[LT] @nmi_bad
  ST r1,r0,#NT_BID
  ; AB id
  LD r1,r0,#NT_MOFF
  LD r2,r0,#NT_MPOS
  LD r3,r0,#NT_MOFF
  LD r4,r0,#NT_MPOS
  ADD r3,r3,r4
  ADDI r3,r3,1
  LD r4,r0,#NT_MLEN
  SUB r4,r4,r2
  SUB r4,r4,r13
  CALL @ntok_vocab_lookup_storage2
  CMP r1,r0
  JMP[LT] @nmi_bad
  ST r1,r0,#NT_CID
  ; store (idA,idB,idAB)
  LD r10,r0,#NT_RANK
  MOVI r4,3
  MUL r5,r10,r4
  LA r6,#SMOL_MERGELIST
  ADD r6,r6,r5
  LD r1,r0,#NT_AID
  ST r1,r6,0
  LD r1,r0,#NT_BID
  ST r1,r6,1
  LD r1,r0,#NT_CID
  ST r1,r6,2
  LD r1,r0,#NT_MOFF
  LD r2,r0,#NT_MLEN
  ADD r1,r1,r2
  ST r1,r0,#NGX_OFF
  MOVI r1,0
  ST r1,r0,#NGX_OFF+1
  ST r0,r0,#NGX_ERR
  LD r1,r0,#NT_RANK
  ADD r1,r1,r13
  ST r1,r0,#NT_RANK
  JMP @nmi_l
nmi_bad:
  LA r1,0xFFFFFFFF
  JMP @nmi_out
nmi_d:
  MOVI r1,0
nmi_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_byte_init -> 0/-1.  Fill SMOL_BYTEID[256].
ntok_byte_init:
  ST r15,r14,0
  ADD r14,r14,r13
  MOVI r7,0
  ST r7,r0,#NT_I
nbi_l:
  LD r7,r0,#NT_I
  MOVI r2,256
  CMP r7,r2
  JMP[GE] @nbi_d
  ADD r8,r7,r0
  MOVI r2,33
  CMP r7,r2
  JMP[LT] @nbi_hole
  MOVI r2,126
  CMP r7,r2
  JMP[LE] @nbi_direct
  MOVI r2,161
  CMP r7,r2
  JMP[LT] @nbi_hole
  MOVI r2,172
  CMP r7,r2
  JMP[LE] @nbi_direct
  MOVI r2,174
  CMP r7,r2
  JMP[LT] @nbi_hole
  JMP @nbi_direct
nbi_hole:
  MOVI r2,32
  CMP r7,r2
  JMP[LE] @nbi_hb
  MOVI r2,160
  CMP r7,r2
  JMP[LE] @nbi_hm
  LA r8,323
  JMP @nbi_direct
nbi_hb:
  MOVI r2,256
  ADD r8,r7,r2
  JMP @nbi_direct
nbi_hm:
  MOVI r2,94
  SUB r8,r7,r2
  MOVI r2,256
  ADD r8,r8,r2
nbi_direct:
  LA r5,#SMOL_ENCTMP
  SHL r5,r5,2
  MOVI r2,0x80
  CMP r8,r2
  JMP[GE] @nbi_two
  STB r8,r5,0
  MOVI r9,1
  JMP @nbi_lookup
nbi_two:
  SHR r3,r8,6
  MOVI r2,0xC0
  BOOL.14 r3,r3,r2
  STB r3,r5,0
  MOVI r2,0x3F
  BOOL.8 r4,r8,r2
  MOVI r2,0x80
  BOOL.14 r4,r4,r2
  ADDI r5,r5,1
  STB r4,r5,0
  MOVI r9,2
nbi_lookup:
  LA r1,#SMOL_ENCTMP
  ADD r2,r9,r0
  CALL @ntok_vocab_lookup_guest
  MOVI r2,0xFFFF
  BOOL.8 r1,r1,r2
  LD r7,r0,#NT_I
  LA r6,#SMOL_BYTEID
  ADD r6,r6,r7
  ST r1,r6,0
  ADD r7,r7,r13
  ST r7,r0,#NT_I
  JMP @nbi_l
nbi_d:
  MOVI r1,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_bpe r1=gptr(word) r2=start r3=len r4=outptr -> count or -1
ntok_bpe:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_GPTR
  ST r2,r0,#NT_START
  ST r3,r0,#NT_GLEN
  ST r4,r0,#NT_OPTR
  MOVI r7,0
nbp_init:
  LD r8,r0,#NT_GLEN
  CMP r7,r8
  JMP[GE] @nbp_ready
  LD r1,r0,#NT_GPTR
  SHL r1,r1,2
  LD r2,r0,#NT_START
  ADD r1,r1,r2
  ADD r1,r1,r7
  LDB r2,r1,0
  LA r3,#SMOL_BYTEID
  ADD r3,r3,r2
  LD r4,r3,0
  MOVI r5,0xFFFF
  CMP r4,r5
  JMP[EQ] @nbp_bad
  LD r3,r0,#NT_OPTR
  ADD r3,r3,r7
  ST r4,r3,0
  ADD r7,r7,r13
  JMP @nbp_init
nbp_ready:
nbp_loop:
  LA r1,0xFFFF
  ST r1,r0,#NT_BESTR
  ST r1,r0,#NT_BESTI
  MOVI r7,0
nbp_scan:
  LD r8,r0,#NT_GLEN
  CMP r7,r8
  JMP[GE] @nbp_scand
  LD r3,r0,#NT_OPTR
  ADD r3,r3,r7
  LD r4,r3,0
  MOVI r5,0xFFFF
  CMP r4,r5
  JMP[EQ] @nbp_nexti
  ADD r9,r7,r13
nbp_findj:
  LD r8,r0,#NT_GLEN
  CMP r9,r8
  JMP[GE] @nbp_scand
  LD r3,r0,#NT_OPTR
  ADD r3,r3,r9
  LD r5,r3,0
  MOVI r6,0xFFFF
  CMP r5,r6
  JMP[NE] @nbp_havej
  ADD r9,r9,r13
  JMP @nbp_findj
nbp_havej:
  ST r7,r0,#NT_I
  ST r9,r0,#NT_J
  ADD r1,r4,r0
  ADD r2,r5,r0
  CALL @ntok_merge_lookup
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[EQ] @nbp_nextj
  SHR r3,r1,16
  ST r3,r0,#NT_RANK
  MOVI r3,0xFFFF
  BOOL.8 r4,r1,r3
  ST r4,r0,#NT_TMP
  LD r3,r0,#NT_RANK
  LD r5,r0,#NT_BESTR
  CMP r3,r5
  JMP[GE] @nbp_nextj
  ST r3,r0,#NT_BESTR
  LD r3,r0,#NT_I
  ST r3,r0,#NT_BESTI
  LD r3,r0,#NT_J
  ST r3,r0,#NT_BESTJ
  LD r3,r0,#NT_TMP
  ST r3,r0,#NT_BESTID
nbp_nextj:
  LD r7,r0,#NT_I
  ADD r7,r7,r13
  JMP @nbp_scan
nbp_nexti:
  ADD r7,r7,r13
  JMP @nbp_scan
nbp_scand:
  LD r3,r0,#NT_BESTI
  LA r4,0xFFFF
  CMP r3,r4
  JMP[EQ] @nbp_compact
  LD r1,r0,#NT_OPTR
  ADD r1,r1,r3
  LD r2,r0,#NT_BESTID
  ST r2,r1,0
  LD r1,r0,#NT_OPTR
  LD r2,r0,#NT_BESTJ
  ADD r1,r1,r2
  MOVI r2,0xFFFF
  ST r2,r1,0
  JMP @nbp_loop
nbp_compact:
  MOVI r7,0
  MOVI r10,0
nbp_c_l:
  LD r8,r0,#NT_GLEN
  CMP r7,r8
  JMP[GE] @nbp_c_d
  LD r1,r0,#NT_OPTR
  ADD r1,r1,r7
  LD r2,r1,0
  MOVI r3,0xFFFF
  CMP r2,r3
  JMP[EQ] @nbp_c_n
  LD r1,r0,#NT_OPTR
  ADD r1,r1,r10
  ST r2,r1,0
  ADD r10,r10,r13
nbp_c_n:
  ADD r7,r7,r13
  JMP @nbp_c_l
nbp_c_d:
  ADD r1,r10,r0
  JMP @nbp_out
nbp_bad:
  LA r1,0xFFFFFFFF
nbp_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ASCII GPT-2/SmolLM pre-tokenizer + full-string encoder.
; ntok_getbyte r1=gptr(word) r2=index -> byte
ntok_getbyte:
  SHL r1,r1,2
  ADD r1,r1,r2
  LDB r1,r1,0
  RET

; ntok_is_letter r1=byte -> 1/0
ntok_is_letter:
  MOVI r2,0x7F
  CMP r1,r2
  JMP[GT] @nil_yes
  MOVI r2,0x20
  BOOL.14 r3,r1,r2
  MOVI r2,0x61
  CMP r3,r2
  JMP[LT] @nil_no
  MOVI r2,0x7A
  CMP r3,r2
  JMP[GT] @nil_no
  MOVI r1,1
  RET
nil_no:
  MOVI r1,0
  RET
nil_yes:
  MOVI r1,1
  RET

; ntok_is_digit r1=byte -> 1/0
ntok_is_digit:
  MOVI r2,0x30
  CMP r1,r2
  JMP[LT] @nid_no
  MOVI r2,0x39
  CMP r1,r2
  JMP[GT] @nid_no
  MOVI r1,1
  RET
nid_no:
  MOVI r1,0
  RET

; ntok_is_ws r1=byte -> 1/0
ntok_is_ws:
  MOVI r2,0x20
  CMP r1,r2
  JMP[EQ] @niw_yes
  MOVI r2,0x09
  CMP r1,r2
  JMP[LT] @niw_no
  MOVI r2,0x0D
  CMP r1,r2
  JMP[GT] @niw_no
niw_yes:
  MOVI r1,1
  RET
niw_no:
  MOVI r1,0
  RET

; ntok_is_punct r1=byte -> 1/0
ntok_is_punct:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_TMP
  CALL @ntok_is_ws
  CMP r1,r0
  JMP[NE] @nip_no
  LD r1,r0,#NT_TMP
  CALL @ntok_is_letter
  CMP r1,r0
  JMP[NE] @nip_no
  LD r1,r0,#NT_TMP
  CALL @ntok_is_digit
  CMP r1,r0
  JMP[NE] @nip_no
  MOVI r1,1
  JMP @nip_out
nip_no:
  MOVI r1,0
nip_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ntok_run r1=gptr r2=start r3=len r4=class(1=letter,2=digit,3=punct,4=ws) -> length
ntok_run:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_GPTR
  ST r2,r0,#NT_I
  ST r3,r0,#NT_GLEN
  ST r4,r0,#NT_CLASS
  MOVI r7,0
nrun_l:
  LD r8,r0,#NT_GLEN
  LD r9,r0,#NT_I
  ADD r9,r9,r7
  CMP r9,r8
  JMP[GE] @nrun_d
  LD r1,r0,#NT_GPTR
  ADD r2,r9,r0
  CALL @ntok_getbyte
  ST r1,r0,#NT_H
  LD r1,r0,#NT_CLASS
  MOVI r2,1
  CMP r1,r2
  JMP[EQ] @nrun_let
  MOVI r2,2
  CMP r1,r2
  JMP[EQ] @nrun_dig
  MOVI r2,3
  CMP r1,r2
  JMP[EQ] @nrun_pun
  LD r1,r0,#NT_H
  CALL @ntok_is_ws
  JMP @nrun_chk
nrun_let:
  LD r1,r0,#NT_H
  CALL @ntok_is_letter
  JMP @nrun_chk
nrun_dig:
  LD r1,r0,#NT_H
  CALL @ntok_is_digit
  JMP @nrun_chk
nrun_pun:
  LD r1,r0,#NT_H
  CALL @ntok_is_punct
nrun_chk:
  CMP r1,r0
  JMP[EQ] @nrun_d
  ADD r7,r7,r13
  JMP @nrun_l
nrun_d:
  ADD r1,r7,r0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ntok_contraction r1=gptr r2=start r3=len -> length or 0
ntok_contraction:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_GPTR
  ST r2,r0,#NT_I
  ST r3,r0,#NT_GLEN
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  CALL @ntok_getbyte
  MOVI r2,0x27
  CMP r1,r2
  JMP[NE] @nco_no
  LD r1,r0,#NT_I
  ADD r1,r1,r13
  LD r2,r0,#NT_GLEN
  CMP r1,r2
  JMP[GE] @nco_no
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  ADD r2,r2,r13
  CALL @ntok_getbyte
  ST r1,r0,#NT_H
  MOVI r2,0x72
  CMP r1,r2
  JMP[EQ] @nco_3
  MOVI r2,0x76
  CMP r1,r2
  JMP[EQ] @nco_3
  MOVI r2,0x6C
  CMP r1,r2
  JMP[EQ] @nco_3
  MOVI r2,0x73
  CMP r1,r2
  JMP[EQ] @nco_2
  MOVI r2,0x74
  CMP r1,r2
  JMP[EQ] @nco_2
  MOVI r2,0x6D
  CMP r1,r2
  JMP[EQ] @nco_2
  MOVI r2,0x64
  CMP r1,r2
  JMP[EQ] @nco_2
  JMP @nco_no
nco_3:
  LD r1,r0,#NT_I
  ADD r1,r1,r13
  ADD r1,r1,r13
  LD r2,r0,#NT_GLEN
  CMP r1,r2
  JMP[GE] @nco_no
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  ADD r2,r2,r13
  ADD r2,r2,r13
  CALL @ntok_getbyte
  MOVI r2,0x65
  CMP r1,r2
  JMP[EQ] @nco_3ok
  MOVI r2,0x6C
  CMP r1,r2
  JMP[EQ] @nco_3ok
  JMP @nco_no
nco_3ok:
  MOVI r1,3
  JMP @nco_out
nco_2:
  MOVI r1,2
  JMP @nco_out
nco_no:
  MOVI r1,0
nco_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ntok_pt_match r1=gptr r2=start r3=len -> match length (>=1)
ntok_pt_match:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_GPTR
  ST r2,r0,#NT_I
  ST r3,r0,#NT_GLEN
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  CALL @ntok_getbyte
  ST r1,r0,#NT_H
  CALL @ntok_is_digit
  CMP r1,r0
  JMP[NE] @npm_one
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  LD r3,r0,#NT_GLEN
  CALL @ntok_contraction
  CMP r1,r0
  JMP[NE] @npm_out
  LD r1,r0,#NT_H
  CALL @ntok_is_letter
  CMP r1,r0
  JMP[NE] @npm_let
  LD r1,r0,#NT_H
  MOVI r2,0x20
  CMP r1,r2
  JMP[NE] @npm_nospace
  LD r1,r0,#NT_I
  ADD r1,r1,r13
  LD r2,r0,#NT_GLEN
  CMP r1,r2
  JMP[GE] @npm_nospace
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  ADD r2,r2,r13
  CALL @ntok_getbyte
  ST r1,r0,#NT_TMP
  CALL @ntok_is_letter
  CMP r1,r0
  JMP[NE] @npm_slet
  LD r1,r0,#NT_TMP
  CALL @ntok_is_digit
  CMP r1,r0
  JMP[NE] @npm_sdig
  LD r1,r0,#NT_TMP
  CALL @ntok_is_punct
  CMP r1,r0
  JMP[NE] @npm_spun
npm_nospace:
  LD r1,r0,#NT_H
  CALL @ntok_is_punct
  CMP r1,r0
  JMP[NE] @npm_pun
  LD r1,r0,#NT_H
  CALL @ntok_is_ws
  CMP r1,r0
  JMP[NE] @npm_ws
  JMP @npm_one
npm_let:
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  LD r3,r0,#NT_GLEN
  MOVI r4,1
  CALL @ntok_run
  JMP @npm_out
npm_pun:
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  LD r3,r0,#NT_GLEN
  MOVI r4,3
  CALL @ntok_run
  JMP @npm_out
npm_slet:
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  ADD r2,r2,r13
  LD r3,r0,#NT_GLEN
  MOVI r4,1
  CALL @ntok_run
  ADD r1,r1,r13
  JMP @npm_out
npm_sdig:
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  ADD r2,r2,r13
  LD r3,r0,#NT_GLEN
  MOVI r4,2
  CALL @ntok_run
  ADD r1,r1,r13
  JMP @npm_out
npm_spun:
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  ADD r2,r2,r13
  LD r3,r0,#NT_GLEN
  MOVI r4,3
  CALL @ntok_run
  ADD r1,r1,r13
  JMP @npm_out
npm_ws:
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  LD r3,r0,#NT_GLEN
  MOVI r4,4
  CALL @ntok_run
  ST r1,r0,#NT_TMP
  LD r2,r0,#NT_I
  ADD r2,r2,r1
  LD r3,r0,#NT_GLEN
  CMP r2,r3
  JMP[GE] @npm_ws_out
  LD r2,r0,#NT_TMP
  MOVI r3,1
  CMP r2,r3
  JMP[LE] @npm_one
  SUB r1,r2,r13
  JMP @npm_out
npm_ws_out:
  LD r1,r0,#NT_TMP
  JMP @npm_out
npm_one:
  MOVI r1,1
npm_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ntok_encode r1=gptr r2=len r3=outptr -> count or -1
ntok_encode:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_ENC_G
  ST r2,r0,#NT_ENC_L
  ST r3,r0,#NT_ENC_O
  MOVI r1,0
  ST r1,r0,#NT_ENC_I
  ST r1,r0,#NT_ENC_OC
nen_l:
  LD r1,r0,#NT_ENC_I
  LD r2,r0,#NT_ENC_L
  CMP r1,r2
  JMP[GE] @nen_d
  LD r1,r0,#NT_ENC_G
  LD r2,r0,#NT_ENC_I
  LD r3,r0,#NT_ENC_L
  CALL @ntok_special_match
  ADD r3,r2,r0
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[EQ] @nen_normal
  ST r3,r0,#NT_ENC_ML
  LD r3,r0,#NT_ENC_O
  LD r4,r0,#NT_ENC_OC
  ADD r3,r3,r4
  ST r1,r3,0
  LD r2,r0,#NT_ENC_OC
  ADD r2,r2,r13
  ST r2,r0,#NT_ENC_OC
  JMP @nen_adv
nen_normal:
  LD r1,r0,#NT_ENC_G
  LD r2,r0,#NT_ENC_I
  LD r3,r0,#NT_ENC_L
  CALL @ntok_pt_match
  ST r1,r0,#NT_ENC_ML
  LD r4,r0,#NT_ENC_O
  LD r5,r0,#NT_ENC_OC
  ADD r4,r4,r5
  LD r1,r0,#NT_ENC_G
  LD r2,r0,#NT_ENC_I
  LD r3,r0,#NT_ENC_ML
  CALL @ntok_bpe
  CMP r1,r0
  JMP[LT] @nen_bad
  LD r2,r0,#NT_ENC_OC
  ADD r2,r2,r1
  ST r2,r0,#NT_ENC_OC
nen_adv:
  LD r2,r0,#NT_ENC_I
  LD r3,r0,#NT_ENC_ML
  ADD r2,r2,r3
  ST r2,r0,#NT_ENC_I
  JMP @nen_l
nen_d:
  LD r1,r0,#NT_ENC_OC
  JMP @nen_out
nen_bad:
  LA r1,0xFFFFFFFF
nen_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_special_init -> 0/-1.  Collect vocab tokens that look like <...>
; (the SmolLM chat/FIM special tokens) into SMOL_SPECIAL entries:
;   +0 id, +1 storage offset, +2 length.
ntok_special_init:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r0,r0,#NGX_ERR
  MOVI r10,0
  MOVI r11,0
nsp_l:
  LD r9,r0,#SMOL_TOKENS_N
  CMP r11,r9
  JMP[GE] @nsp_d
  LA r3,#SMOL_TOKTAB
  ADD r3,r3,r11
  LD r4,r3,0
  LD r5,r3,1
  SUB r5,r5,r4
  SUB r7,r9,r13
  CMP r11,r7
  JMP[EQ] @nsp_last
  MOVI r7,8
  SUB r5,r5,r7
nsp_last:
  MOVI r7,4
  CMP r5,r7
  JMP[LT] @nsp_next
  ST r4,r0,#NT_SPOFF
  ST r5,r0,#NT_SPLEN
  ST r11,r0,#NT_SPID
  LD r1,r0,#NT_SPOFF
  MOVI r2,0
  CALL @ng_u8
  MOVI r2,0x3C
  CMP r1,r2
  JMP[NE] @nsp_next
  LD r1,r0,#NT_SPOFF
  LD r2,r0,#NT_SPLEN
  ADD r1,r1,r2
  SUB r1,r1,r13
  MOVI r2,0
  CALL @ng_u8
  MOVI r2,0x3E
  CMP r1,r2
  JMP[NE] @nsp_next
  MOVI r4,4
  MUL r5,r10,r4
  LA r6,#SMOL_SPECIAL
  ADD r6,r6,r5
  LD r1,r0,#NT_SPID
  ST r1,r6,0
  LD r1,r0,#NT_SPOFF
  ST r1,r6,1
  LD r1,r0,#NT_SPLEN
  ST r1,r6,2
  ADD r10,r10,r13
  MOVI r7,64
  CMP r10,r7
  JMP[GE] @nsp_d
nsp_next:
  ADD r11,r11,r13
  JMP @nsp_l
nsp_d:
  LA r6,#SMOL_SPECIAL_N
  ST r10,r6,0
  MOVI r1,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_special_match r1=gptr(word) r2=start r3=len
;   -> r1=id, r2=token length; or r1=-1, r2=0
ntok_special_match:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_GPTR
  ST r2,r0,#NT_I
  ST r3,r0,#NT_SPTEXT
  MOVI r10,0
nsm_l:
  LA r9,#SMOL_SPECIAL_N
  LD r9,r9,0
  CMP r10,r9
  JMP[GE] @nsm_no
  MOVI r4,4
  MUL r5,r10,r4
  LA r6,#SMOL_SPECIAL
  ADD r6,r6,r5
  LD r7,r6,2
  LD r8,r0,#NT_I
  ADD r8,r8,r7
  LD r9,r0,#NT_SPTEXT
  CMP r8,r9
  JMP[GT] @nsm_next
  LD r1,r0,#NT_GPTR
  LD r2,r0,#NT_I
  LD r3,r6,2
  LD r4,r6,1
  LD r5,r6,2
  CALL @ntok_streq_guest_at
  CMP r1,r0
  JMP[NE] @nsm_found
nsm_next:
  ADD r10,r10,r13
  JMP @nsm_l
nsm_found:
  LD r1,r6,0
  LD r2,r6,2
  JMP @nsm_out
nsm_no:
  LA r1,0xFFFFFFFF
  MOVI r2,0
nsm_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; ntok_streq_guest_at r1=gptr(word) r2=start r3=glen r4=soff r5=slen -> 1/0
ntok_streq_guest_at:
  ST r15,r14,0
  ADD r14,r14,r13
  CMP r3,r5
  JMP[NE] @nsa_no
  SHL r1,r1,2
  ADD r1,r1,r2
  ST r1,r0,#NT_BA
  ST r4,r0,#NGX_OFF
  MOVI r5,0
  ST r5,r0,#NGX_OFF+1
  ST r0,r0,#NGX_ERR
  ST r3,r0,#NT_GLEN
  MOVI r7,0
nsa_l:
  LD r8,r0,#NT_GLEN
  CMP r7,r8
  JMP[GE] @nsa_yes
  LD r1,r0,#NT_BA
  ADD r1,r1,r7
  LDB r9,r1,0
  LD r1,r0,#NGX_OFF
  LD r2,r0,#NGX_OFF+1
  CALL @ng_u8
  CMP r9,r1
  JMP[NE] @nsa_no
  CALL @ng_inc8
  ADD r7,r7,r13
  JMP @nsa_l
nsa_yes:
  MOVI r1,1
  JMP @nsa_out
nsa_no:
  MOVI r1,0
nsa_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

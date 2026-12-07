; nmod_smol.nas - SmolLM2-135M Q4_0 native model loader and forward driver.
;
; Everything here is NaN product code.  The model file is read from the raw
; ATA disk (nan_cli --disk) with src/lib/ata.nas, parsed with src/lib/ngguf.nas,
; and every quantized tensor is converted once into the nq4 word-aligned
; layout with ngguf_blocks_to_nq4.  No host preprocessing is in the path.
;
; Memory map (guest word addresses unless noted):
;   staging  0x01000000 .. 0x01de8b80   (byte 0x04000000, 91,893,248 B)
;   arena    0x02600000 .. 0x03d7e400   (byte 0x09800000, converted blocks)
;   workspace 0x03f00000 .. 0x03f20000  (byte 0x0fc00000)
;
; API:
;   smol_load r1=sectors r2=staging word -> 0/-1
;   smol_forward1 r1=token id r2=logits out -> 0/-1
;   smol_argmax is nmod_argmax from nmodel.
;
; Plan:
;   SMOL_PLAN + layer*12:
;     +0 Wq +1 Wk +2 Wv +3 Wo +4 Wgate +5 Wup +6 Wdown
;     +7 attn_norm +8 ffn_norm +9 down stride words
;     +10 down dot fn +11 presence mask
;   SMOL_EMBD, SMOL_EMBD_STRIDE, SMOL_OUTNORM, SMOL_LAYERS at SMOL_PLAN+360.

.include "ata.nas"
.include "ngguf.nas"
.include "nmod_gqa.nas"
.include "nq_kernels.nas"
.include "ntok.nas"

.equ SMOL_FILE_BYTES 91893088
.equ SMOL_SECTORS    179479

.equ SMOL_STAGE_B    0x04000000
.equ SMOL_STAGE_W    0x01000000
.equ SMOL_ARENA_W    0x02600000
.equ SMOL_ARENA_END  0x03D7E400

.equ SMOL_PLAN 0x03F00000
.equ SMOL_EMBD 0x03F00168
.equ SMOL_EMBD_STR 0x03F00169
.equ SMOL_OUTNORM 0x03F0016A
.equ SMOL_LAYERS 0x03F0016B
.equ SMOL_WQARR 0x03F00170
.equ SMOL_WKARR 0x03F0017A
.equ SMOL_WVARR 0x03F0017E
.equ SMOL_HDR 0x03F00190
.equ SMOL_TENS 0x03F00200

.equ SMOL_X 0x03F05000
.equ SMOL_XNORM 0x03F06000
.equ SMOL_QBUF 0x03F07000
.equ SMOL_KBUF 0x03F08000
.equ SMOL_VBUF 0x03F09000
.equ SMOL_CTXB 0x03F0A000
.equ SMOL_CONCAT 0x03F0B000
.equ SMOL_OUTB 0x03F0C000
.equ SMOL_GATEB 0x03F0D000
.equ SMOL_UPB 0x03F0F000
.equ SMOL_LOGITS 0x03F11000
.equ SMOL_GQACTX 0x03F1E000
.equ SMOL_TOKENS_OFF 0x03F04600
.equ SMOL_TOKENS_N   0x03F04601
.equ SMOL_MERGES_OFF 0x03F04602
.equ SMOL_MERGES_N   0x03F04603
.equ SMOL_TOKTAB     0x03D80000
.equ SMOL_VOCABH     0x03D90000
.equ SMOL_MERGELIST  0x03DB0000
.equ SMOL_BYTEID     0x03E30000
.equ SMOL_ENCTMP     0x03E31000
.equ SMOL_SPECIAL    0x03E32000
.equ SMOL_SPECIAL_N  0x03E32100
.equ SMOL_SCR        0x6F00
.equ SMOL_O_EMBD     360
.equ SMOL_O_EMBD_STR 361
.equ SMOL_O_OUTNORM  362
.equ SMOL_O_LAYERS   363

.equ SMOL_ROPETAB    0x037A2000
.equ SMOL_MLPSAVE    0x0378F800
.equ SMOL_EPS        0x3727C5AC      ; f32 1e-5
.equ SMOL_DIM        576
.equ SMOL_FF         1536
.equ SMOL_VOCAB      49152
.equ SMOL_NQ         9
.equ SMOL_NKV        3
.equ SMOL_HEAD       64
.equ SMOL_HIDDEN     18             ; 576/32
.equ SMOL_FFBLK      48             ; 1536/32

; ---------------------------------------------------------------------------
; smol_load: r1=sector count r2=staging word address -> 0/-1.
smol_load:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#SMOL_SCR+0
  ST r2,r0,#SMOL_SCR+1
  ST r0,r0,#SMOL_SCR+2

smol_rd_l:
  LD r1,r0,#SMOL_SCR+0
  CMP r1,r0
  JMP[EQ] @smol_rd_d
  LD r1,r0,#SMOL_SCR+2
  LD r2,r0,#SMOL_SCR+1
  CALL @ata_read28
  LD r1,r0,#SMOL_SCR+2
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+2
  LD r1,r0,#SMOL_SCR+1
  MOVI r2,128
  ADD r1,r1,r2
  ST r1,r0,#SMOL_SCR+1
  LD r1,r0,#SMOL_SCR+0
  SUB r1,r1,r13
  ST r1,r0,#SMOL_SCR+0
  JMP @smol_rd_l

smol_rd_d:
  JMP @smol_prepare
smol_parse:
  ST r15,r14,0
  ADD r14,r14,r13

  ; storage capability over the staged file
  LA r1,#SMOL_STAGE_B
  MOVI r2,0
  LA r3,#SMOL_FILE_BYTES
  MOVI r4,0
  MOVI r5,1
  MOVI r6,0
  CALL @nkv_storage_create
  CMP r1,r0
  JMP[EQ] @smol_parse_fail
  ST r1,r0,#SMOL_SCR+3

  ; parse GGUF header, metadata, tensor table (272 records)
  LD r1,r0,#SMOL_SCR+3
  LA r2,#SMOL_HDR
  LA r3,#SMOL_TENS
  MOVI r4,272
  CALL @ngguf_parse
  CMP r1,r0
  JMP[NE] @smol_parse_fail

  ; header sanity (base register: header lives above 64 KiB)
  LA r6,#SMOL_HDR
  LD r1,r6,0
  LA r2,#NG_MAGIC
  CMP r1,r2
  JMP[NE] @smol_parse_fail
  LD r1,r6,1
  MOVI r2,3
  CMP r1,r2
  JMP[NE] @smol_parse_fail
  LD r1,r6,2
  MOVI r2,272
  CMP r1,r2
  JMP[NE] @smol_parse_fail
  LD r1,r6,11
  MOVI r2,272
  CMP r1,r2
  JMP[NE] @smol_parse_fail

  MOVI r1,0
  JMP @smol_parse_out
smol_parse_fail:
  LA r1,0xFFFFFFFF
smol_parse_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; smol_tok_init -> 0/-1.  Build the vocab string-offset table from the GGUF
; tokenizer.ggml.tokens array (offsets are storage-relative bytes).
smol_tok_init:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r9,r0,#SMOL_TOKENS_N
  CMP r9,r0
  JMP[NE] @tok_have
  MOVI r1,0
  JMP @tok_out
tok_have:
  ST r0,r0,#NGX_ERR
  LD r1,r0,#SMOL_TOKENS_OFF
  ST r1,r0,#NGX_OFF
  MOVI r1,0
  ST r1,r0,#NGX_OFF+1
  LD r9,r0,#SMOL_TOKENS_N
  LA r10,#SMOL_TOKTAB
  MOVI r11,0
tok_l:
  CMP r11,r9
  JMP[GE] @tok_d
  LD r1,r0,#NGX_OFF
  LD r2,r0,#NGX_OFF+1
  CALL @ng_u64
  ADD r6,r1,r0
  ADD r7,r2,r0
  LD r1,r0,#NGX_OFF
  ST r1,r10,0
  ADD r10,r10,r13
  ADD r1,r6,r0
  ADD r2,r7,r0
  CALL @ng_skip
  ADD r11,r11,r13
  JMP @tok_l
tok_d:
  LD r1,r0,#NGX_OFF
  ST r1,r10,0
  LD r1,r0,#NGX_ERR
  CMP r1,r0
  JMP[NE] @tok_bad
  MOVI r1,0
  JMP @tok_out
tok_bad:
  LA r1,0xFFFFFFFF
tok_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

smol_prepare:
  CALL @smol_parse
  CMP r1,r0
  JMP[NE] @smol_fail

  ; build the tokenizer/encoder tables once, before the tensor conversion
  CALL @smol_tok_init
  CMP r1,r0
  JMP[NE] @smol_fail
  CALL @ntok_vocab_init
  CMP r1,r0
  JMP[NE] @smol_fail
  CALL @ntok_merge_init
  CMP r1,r0
  JMP[NE] @smol_fail
  CALL @ntok_byte_init
  CMP r1,r0
  JMP[NE] @smol_fail
  CALL @ntok_special_init
  CMP r1,r0
  JMP[NE] @smol_fail

  ; zero the plan (12*30 + 12 header words)
  LA r1,#SMOL_PLAN
  MOVI r2,372
smol_zp:
  CMP r2,r0
  JMP[EQ] @smol_zpd
  ST r0,r1,0
  ADD r1,r1,r13
  SUB r2,r2,r13
  JMP @smol_zp
smol_zpd:
  ST r0,r0,#SMOL_SCR+10        ; record index
  ST r0,r0,#SMOL_SCR+25        ; arena cursor (words)

smol_rec_l:
  LD r1,r0,#SMOL_SCR+10
  MOVI r2,272
  CMP r1,r2
  JMP[GE] @smol_rec_d
  SHL r2,r1,6
  LA r3,#SMOL_TENS
  ADD r3,r3,r2
  ST r3,r0,#SMOL_SCR+11        ; record

  ; name pointer and length
  LD r1,r3,#NG_T_NAMELEN
  ST r1,r0,#SMOL_SCR+12
  LD r1,r3,#NG_T_NAMEOFF
  LD r2,r3,#NG_T_NAMEOFF+1
  CMP r2,r0
  JMP[NE] @smol_fail
  LA r2,#SMOL_STAGE_B
  ADD r1,r1,r2
  ST r1,r0,#SMOL_SCR+13        ; name byte ptr

  CALL @smol_classify
  CMP r1,r0
  JMP[EQ] @smol_fail
  MOVI r4,1
  CMP r1,r4
  JMP[EQ] @smol_embd
  MOVI r4,2
  CMP r1,r4
  JMP[EQ] @smol_outnorm

  ; layer tensor: r2=layer r3=code
  ST r2,r0,#SMOL_SCR+14
  ST r3,r0,#SMOL_SCR+15
  MOVI r4,12
  MUL r5,r2,r4
  LA r6,#SMOL_PLAN
  ADD r6,r6,r5
  ST r6,r0,#SMOL_SCR+16        ; plan entry

  ; bit for this slot
  ADDI r7,r3,-1
  LA r4,@smol_bits
  ADD r4,r4,r7
  LD r7,r4,0
  LD r4,r6,11
  BOOL.8 r5,r4,r7
  CMP r5,r0
  JMP[NE] @smol_fail
  BOOL.14 r4,r4,r7
  ST r4,r6,11

  ; code 8/9 are F32 norms; 1..7 convert blocks
  MOVI r5,8
  CMP r3,r5
  JMP[GE] @smol_norm
  LD r1,r0,#SMOL_SCR+11
  CALL @smol_shape_check
  CMP r1,r0
  JMP[EQ] @smol_fail
  LD r1,r0,#SMOL_SCR+11
  CALL @smol_convert
  CMP r1,r0
  JMP[EQ] @smol_fail
  ; r1=ptr r2=stride words r3=dot fn r4=family
  LD r5,r0,#SMOL_SCR+16
  LD r6,r0,#SMOL_SCR+15
  ADDI r6,r6,-1
  ADD r5,r5,r6
  ST r1,r5,0
  ; down (code 7) keeps stride and dot; others are Q4_0 stride 5
  MOVI r7,7
  LD r6,r0,#SMOL_SCR+15
  CMP r6,r7
  JMP[NE] @smol_rec_next
  LD r5,r0,#SMOL_SCR+16
  ST r2,r5,9
  ST r3,r5,10
  JMP @smol_rec_next

smol_norm:
  LD r1,r0,#SMOL_SCR+11
  CALL @smol_f32ptr
  CMP r1,r0
  JMP[EQ] @smol_fail
  LD r5,r0,#SMOL_SCR+16
  LD r6,r0,#SMOL_SCR+15
  ADDI r6,r6,-1
  ADD r5,r5,r6
  ST r1,r5,0
  JMP @smol_rec_next

smol_embd:
  LD r1,r0,#SMOL_SCR+11
  ST r0,r0,#SMOL_SCR+15
  CALL @smol_shape_check
  CMP r1,r0
  JMP[EQ] @smol_fail
  LD r1,r0,#SMOL_SCR+11
  CALL @smol_convert
  CMP r1,r0
  JMP[EQ] @smol_fail
  LA r6,#SMOL_PLAN
  ST r1,r6,#SMOL_O_EMBD
  ST r2,r6,#SMOL_O_EMBD_STR
  JMP @smol_rec_next

smol_outnorm:
  LD r1,r0,#SMOL_SCR+11
  CALL @smol_f32ptr
  CMP r1,r0
  JMP[EQ] @smol_fail
  LA r6,#SMOL_PLAN
  ST r1,r6,#SMOL_O_OUTNORM

smol_rec_next:
  LD r1,r0,#SMOL_SCR+10
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+10
  JMP @smol_rec_l

smol_rec_d:
  ; every layer must have all nine tensors
  ST r0,r0,#SMOL_SCR+17
smol_lay_l:
  LD r1,r0,#SMOL_SCR+17
  MOVI r2,30
  CMP r1,r2
  JMP[GE] @smol_lay_d
  MOVI r3,12
  MUL r4,r1,r3
  LA r5,#SMOL_PLAN
  ADD r5,r5,r4
  LD r6,r5,11
  MOVI r7,0x1FF
  CMP r6,r7
  JMP[NE] @smol_fail
  LD r6,r5,0
  CMP r6,r0
  JMP[EQ] @smol_fail
  LD r6,r5,6
  CMP r6,r0
  JMP[EQ] @smol_fail
  LD r6,r5,9
  CMP r6,r0
  JMP[EQ] @smol_fail
  LD r6,r5,10
  CMP r6,r0
  JMP[EQ] @smol_fail
  LD r1,r0,#SMOL_SCR+17
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+17
  JMP @smol_lay_l
smol_lay_d:
  LA r6,#SMOL_PLAN
  LD r1,r6,#SMOL_O_EMBD
  CMP r1,r0
  JMP[EQ] @smol_fail
  LD r1,r6,#SMOL_O_EMBD_STR
  MOVI r2,9
  CMP r1,r2
  JMP[NE] @smol_fail
  LD r1,r6,#SMOL_O_OUTNORM
  CMP r1,r0
  JMP[EQ] @smol_fail
  MOVI r1,30
  ST r1,r6,#SMOL_O_LAYERS
  MOVI r1,0
  JMP @smol_out
smol_fail:
  LA r1,0xFFFFFFFF
smol_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; smol_classify: r1=record -> r1=1 embedding, 2 output_norm, 3 layer, 0 bad;
; r2=layer, r3=code (1..9).
smol_classify:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r6,r0,#SMOL_SCR+13
  LD r7,r0,#SMOL_SCR+12

  ; token_embd.weight: len 17, 't'
  MOVI r2,17
  CMP r7,r2
  JMP[NE] @sc_not_tok
  LDB r3,r6,0
  MOVI r2,0x74
  CMP r3,r2
  JMP[NE] @sc_not_tok
  LDB r3,r6,5
  MOVI r2,0x5F
  CMP r3,r2
  JMP[NE] @sc_bad
  LDB r3,r6,10
  MOVI r2,0x2E
  CMP r3,r2
  JMP[NE] @sc_bad
  MOVI r1,1
  JMP @sc_out
sc_not_tok:
  ; output_norm.weight: len 18, 'o'
  MOVI r2,18
  CMP r7,r2
  JMP[NE] @sc_layer
  LDB r3,r6,0
  MOVI r2,0x6F
  CMP r3,r2
  JMP[NE] @sc_layer
  LDB r3,r6,6
  MOVI r2,0x5F
  CMP r3,r2
  JMP[NE] @sc_bad
  MOVI r1,2
  JMP @sc_out

sc_layer:
  CMP r7,r0
  JMP[LE] @sc_bad
  LDB r3,r6,0
  MOVI r2,0x62
  CMP r3,r2
  JMP[NE] @sc_bad
  LDB r3,r6,1
  MOVI r2,0x6C
  CMP r3,r2
  JMP[NE] @sc_bad
  LDB r3,r6,2
  MOVI r2,0x6B
  CMP r3,r2
  JMP[NE] @sc_bad
  LDB r3,r6,3
  MOVI r2,0x2E
  CMP r3,r2
  JMP[NE] @sc_bad

  ; digits
  MOVI r4,4
  MOVI r5,0
sc_dig:
  MOVI r2,10
  CMP r4,r7
  JMP[GE] @sc_bad
  ADD r1,r6,r4
  LDB r3,r1,0
  MOVI r2,0x30
  CMP r3,r2
  JMP[LT] @sc_digd
  MOVI r2,0x39
  CMP r3,r2
  JMP[GT] @sc_digd
  MOVI r2,10
  MUL r5,r5,r2
  ADDI r3,r3,-0x30
  ADD r5,r5,r3
  ADD r4,r4,r13
  JMP @sc_dig
sc_digd:
  MOVI r2,0x2E
  CMP r3,r2
  JMP[NE] @sc_bad
  MOVI r2,30
  CMP r5,r2
  JMP[GE] @sc_bad
  ADD r1,r4,r13
  ADD r1,r6,r1
  SUB r2,r7,r1
  ADD r2,r2,r6
  ADD r3,r1,r0
  ADD r1,r3,r0
  ADD r2,r7,r0
  SUB r2,r2,r4
  SUB r2,r2,r13
  CALL @smol_suffix
  CMP r1,r0
  JMP[EQ] @sc_bad
  ADD r3,r1,r0
  ADD r2,r5,r0
  MOVI r1,3
  JMP @sc_out
sc_bad:
  MOVI r1,0
sc_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=suffix byte ptr r2=len -> code 1..9 or 0.
smol_suffix:
  MOVI r6,12
  CMP r2,r6
  JMP[NE] @ss_18
  LDB r6,r1,0
  MOVI r7,0x61
  CMP r6,r7
  JMP[NE] @ss_zero
  LDB r6,r1,5
  MOVI r7,0x71
  CMP r6,r7
  JMP[EQ] @ss_q
  MOVI r7,0x6B
  CMP r6,r7
  JMP[EQ] @ss_k
  MOVI r7,0x76
  CMP r6,r7
  JMP[EQ] @ss_v
  JMP @ss_zero
ss_q:
  MOVI r1,1
  RET
ss_k:
  MOVI r1,2
  RET
ss_v:
  MOVI r1,3
  RET
ss_18:
  MOVI r6,18
  CMP r2,r6
  JMP[NE] @ss_16
  LDB r6,r1,0
  MOVI r7,0x61
  CMP r6,r7
  JMP[NE] @ss_zero
  LDB r6,r1,5
  MOVI r7,0x6F
  CMP r6,r7
  JMP[NE] @ss_zero
  MOVI r1,4
  RET
ss_16:
  MOVI r6,16
  CMP r2,r6
  JMP[NE] @ss_13
  LDB r6,r1,0
  MOVI r7,0x61
  CMP r6,r7
  JMP[NE] @ss_zero
  LDB r6,r1,5
  MOVI r7,0x6E
  CMP r6,r7
  JMP[NE] @ss_zero
  MOVI r1,8
  RET
ss_13:
  MOVI r6,13
  CMP r2,r6
  JMP[NE] @ss_15
  LDB r6,r1,0
  MOVI r7,0x61
  CMP r6,r7
  JMP[EQ] @ss_attn13
  MOVI r7,0x66
  CMP r6,r7
  JMP[NE] @ss_zero
  LDB r6,r1,4
  MOVI r7,0x75
  CMP r6,r7
  JMP[NE] @ss_zero
  MOVI r1,6
  RET
ss_attn13:
  LDB r6,r1,5
  MOVI r7,0x71
  CMP r6,r7
  JMP[EQ] @ss_q
  MOVI r7,0x6B
  CMP r6,r7
  JMP[EQ] @ss_k
  MOVI r7,0x76
  CMP r6,r7
  JMP[EQ] @ss_v
  JMP @ss_zero
ss_15:
  MOVI r6,15
  CMP r2,r6
  JMP[NE] @ss_zero
  LDB r6,r1,0
  MOVI r7,0x66
  CMP r6,r7
  JMP[NE] @ss_zero
  LDB r6,r1,4
  MOVI r7,0x67
  CMP r6,r7
  JMP[EQ] @ss_gate
  MOVI r7,0x64
  CMP r6,r7
  JMP[EQ] @ss_down
  MOVI r7,0x6E
  CMP r6,r7
  JMP[EQ] @ss_norm
ss_zero:
  MOVI r1,0
  RET
ss_gate:
  MOVI r1,5
  RET
ss_down:
  MOVI r1,7
  RET
ss_norm:
  MOVI r1,9
  RET

; ---------------------------------------------------------------------------
; Validate the shape/dtype for the code in SMOL_SCR+15 against the fixture.
; r1=record -> r1=1 ok, 0 bad.
smol_shape_check:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#SMOL_SCR+20
  LD r2,r0,#SMOL_SCR+15
  CMP r2,r0
  JMP[EQ] @ssc_embd
  MOVI r3,2
  CMP r2,r3
  JMP[EQ] @ssc_576_192
  MOVI r3,3
  CMP r2,r3
  JMP[EQ] @ssc_576_192
  MOVI r3,4
  CMP r2,r3
  JMP[EQ] @ssc_576_576
  MOVI r3,7
  CMP r2,r3
  JMP[EQ] @ssc_1536_576
  MOVI r3,1
  CMP r2,r3
  JMP[EQ] @ssc_576_576
  MOVI r3,6
  CMP r2,r3
  JMP[EQ] @ssc_576_1536
  MOVI r3,5
  CMP r2,r3
  JMP[EQ] @ssc_576_1536
  MOVI r3,8
  CMP r2,r3
  JMP[EQ] @ssc_norm
  MOVI r3,9
  CMP r2,r3
  JMP[EQ] @ssc_norm
  JMP @ssc_bad
ssc_576_192:
  MOVI r4,576
  MOVI r5,192
  JMP @ssc_q4
ssc_576_576:
  MOVI r4,576
  MOVI r5,576
  JMP @ssc_q4
ssc_576_1536:
  MOVI r4,576
  MOVI r5,1536
  JMP @ssc_q4
ssc_1536_576:
  MOVI r4,1536
  MOVI r5,576
ssc_q4:
  LD r1,r0,#SMOL_SCR+20
  LD r2,r1,#NG_T_DTYPE
  MOVI r3,2
  CMP r2,r3
  JMP[EQ] @ssc_dims
  MOVI r3,3
  CMP r2,r3
  JMP[NE] @ssc_bad
ssc_dims:
  LD r2,r1,#NG_T_NDIMS
  MOVI r3,2
  CMP r2,r3
  JMP[NE] @ssc_bad
  LD r2,r1,#NG_T_DIMS
  CMP r2,r4
  JMP[NE] @ssc_bad
  LD r2,r1,#NG_T_DIMS+1
  CMP r2,r0
  JMP[NE] @ssc_bad
  LD r2,r1,#NG_T_DIMS+2
  CMP r2,r5
  JMP[NE] @ssc_bad
  LD r2,r1,#NG_T_DIMS+3
  CMP r2,r0
  JMP[NE] @ssc_bad
  JMP @ssc_ok
ssc_embd:
  LD r1,r0,#SMOL_SCR+20
  LD r2,r1,#NG_T_DTYPE
  MOVI r3,8
  CMP r2,r3
  JMP[NE] @ssc_bad
  LD r2,r1,#NG_T_NDIMS
  MOVI r3,2
  CMP r2,r3
  JMP[NE] @ssc_bad
  LD r2,r1,#NG_T_DIMS
  MOVI r3,576
  CMP r2,r3
  JMP[NE] @ssc_bad
  LD r2,r1,#NG_T_DIMS+2
  MOVI r3,49152
  CMP r2,r3
  JMP[NE] @ssc_bad
  JMP @ssc_ok
ssc_norm:
  LD r1,r0,#SMOL_SCR+20
  LD r2,r1,#NG_T_DTYPE
  CMP r2,r0
  JMP[NE] @ssc_bad
  LD r2,r1,#NG_T_NDIMS
  MOVI r3,1
  CMP r2,r3
  JMP[NE] @ssc_bad
  LD r2,r1,#NG_T_DIMS
  MOVI r3,576
  CMP r2,r3
  JMP[NE] @ssc_bad
  JMP @ssc_ok
ssc_ok:
  MOVI r1,1
  JMP @ssc_out
ssc_bad:
  MOVI r1,0
ssc_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; smol_convert: r1=record -> r1=ptr r2=stride words r3=dot fn r4=family, or r1=0.
smol_convert:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#SMOL_SCR+21
  CALL @ngguf_tensor_plan
  CMP r1,r0
  JMP[EQ] @smc_bad
  MOVI r4,6
  CMP r1,r4
  JMP[GE] @smc_bad
  MOVI r4,1
  CMP r1,r4
  JMP[EQ] @smc_okfam
  MOVI r4,2
  CMP r1,r4
  JMP[EQ] @smc_okfam
  MOVI r4,5
  CMP r1,r4
  JMP[NE] @smc_bad
smc_okfam:
  ST r1,r0,#SMOL_SCR+22       ; family
  ST r2,r0,#SMOL_SCR+23       ; dest words/block
  LD r1,r0,#SMOL_SCR+21
  LD r2,r1,#NG_T_BLOCKS
  LD r3,r1,#NG_T_BLOCKS+1
  CMP r3,r0
  JMP[NE] @smc_bad
  CMP r2,r0
  JMP[EQ] @smc_bad
  ST r2,r0,#SMOL_SCR+24       ; blocks
  ; cursor and capacity
  LD r2,r0,#SMOL_SCR+25       ; allocated so far (words)
  LA r3,#SMOL_ARENA_W
  ADD r3,r3,r2
  ST r3,r0,#SMOL_SCR+26       ; dest
  LD r1,r0,#SMOL_SCR+21
  LD r3,r0,#SMOL_SCR+24
  LD r2,r0,#SMOL_SCR+26
  CALL @ngguf_blocks_to_nq4
  LD r2,r0,#SMOL_SCR+24
  CMP r1,r2
  JMP[NE] @smc_bad
  ; advance cursor by blocks * dest_words
  LD r1,r0,#SMOL_SCR+24
  LD r2,r0,#SMOL_SCR+23
  MUL r3,r1,r2
  LD r4,r0,#SMOL_SCR+25
  ADD r4,r4,r3
  ST r4,r0,#SMOL_SCR+25
  LA r5,#SMOL_ARENA_W
  ADD r5,r5,r4
  LA r6,#SMOL_ARENA_END
  CMP r5,r6
  JMP[GT] @smc_bad
  ; dot function by family
  LD r1,r0,#SMOL_SCR+22
  MOVI r2,1
  CMP r1,r2
  JMP[EQ] @smc_q4
  MOVI r2,2
  CMP r1,r2
  JMP[EQ] @smc_q41
  LA r3,@nq8_dot32
  JMP @smc_ret
smc_q4:
  LA r3,@nq4_dot32
  JMP @smc_ret
smc_q41:
  LA r3,@nq4_1_dot32
smc_ret:
  LD r1,r0,#SMOL_SCR+26
  LD r2,r0,#SMOL_SCR+23
  LD r4,r0,#SMOL_SCR+22
  JMP @smc_out
smc_bad:
  MOVI r1,0
smc_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=record -> r1=f32 word pointer or 0.
smol_f32ptr:
  LD r2,r1,#NG_T_DTYPE
  CMP r2,r0
  JMP[NE] @sfp_bad
  LD r2,r1,#NG_T_ABSOFF
  LD r3,r1,#NG_T_ABSOFF+1
  CMP r3,r0
  JMP[NE] @sfp_bad
  MOVI r3,3
  BOOL.8 r3,r2,r3
  CMP r3,r0
  JMP[NE] @sfp_bad
  SHR r2,r2,2
  LA r1,#SMOL_STAGE_W
  ADD r1,r1,r2
  RET
sfp_bad:
  MOVI r1,0
  RET

smol_bits:
  .word 1,2,4,8,16,32,64,128,256

; ---------------------------------------------------------------------------
; smol_embed_row r1=token id -> 0/-1.  Writes the dequantized Q8 row to X.
smol_embed_row:
  ST r15,r14,0
  ADD r14,r14,r13
  CMP r1,r0
  JMP[LT] @sme_fail
  MOVI r3,49152
  CMP r1,r3
  JMP[GE] @sme_fail
  LA r4,#SMOL_PLAN
  LD r4,r4,#SMOL_O_EMBD
  MOVI r3,0x4000
  SHL r3,r3,16
  CMP r4,r3
  JMP[GE] @sme_native
  MOVI r2,162
  MUL r3,r1,r2
  LA r4,#SMOL_PLAN
  LD r4,r4,#SMOL_O_EMBD
  ADD r3,r4,r3
  ST r3,r0,#SMOL_SCR+46
  ST r0,r0,#SMOL_SCR+48
sme_b:
  LD r1,r0,#SMOL_SCR+48
  MOVI r2,18
  CMP r1,r2
  JMP[GE] @sme_ok
  MOVI r2,9
  MUL r3,r1,r2
  LD r4,r0,#SMOL_SCR+46
  ADD r3,r4,r3
  ST r3,r0,#SMOL_SCR+47
  ST r0,r0,#SMOL_SCR+49
sme_i:
  LD r1,r0,#SMOL_SCR+49
  MOVI r2,32
  CMP r1,r2
  JMP[GE] @sme_n
  LD r1,r0,#SMOL_SCR+47
  LD r2,r0,#SMOL_SCR+49
  CALL @nq8_dequant
  LD r3,r0,#SMOL_SCR+48
  MOVI r4,32
  MUL r3,r3,r4
  LD r4,r0,#SMOL_SCR+49
  ADD r3,r3,r4
  LA r4,#SMOL_X
  ADD r3,r4,r3
  ST r1,r3,0
  LD r1,r0,#SMOL_SCR+49
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+49
  JMP @sme_i
sme_n:
  LD r1,r0,#SMOL_SCR+48
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+48
  JMP @sme_b
sme_native:
  ; native Q8 row: src = plan EMB + token * EMB_STR
  LA r3,#SMOL_PLAN
  LD r3,r3,#SMOL_O_EMBD_STR
  MUL r3,r1,r3
  ADD r1,r4,r3
  LA r3,#SMOL_X
  MOVI r4,18
  ST r1,r0,#SMOL_SCR+50
  ST r3,r0,#SMOL_SCR+51
  ST r4,r0,#SMOL_SCR+52
  LA r6,#SMOL_KTAB
  LD r1,r6,7
  CODELEN r1
  LD r1,r0,#SMOL_SCR+50
  LD r3,r0,#SMOL_SCR+51
  LD r4,r0,#SMOL_SCR+52
  LD r2,r6,6
  EXECN r2
  MOVI r1,0
  JMP @sme_out
sme_ok:
  MOVI r1,0
  JMP @sme_out
sme_fail:
  LA r1,0xFFFFFFFF
sme_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; smol_layer_step r1=layer (0..29) -> 0/-1.  GQA + SwiGLU MLP + residuals.
smol_gqa_step:
  MOVI r0,0
  MOVI r2,1
  MOVI r3,0
  LA r4,#SMOL_X
  MOVI r5,0
  JMP @smol_gqa_step_n
smol_gqa_step_n:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r2,r0,#SMOL_SCR+80
  ST r3,r0,#SMOL_SCR+81
  ST r4,r0,#SMOL_SCR+82
  ST r5,r0,#SMOL_SCR+83
  CMP r1,r0
  JMP[LT] @sml_fail
  MOVI r2,30
  CMP r1,r2
  JMP[GE] @sml_fail
  ST r1,r0,#SMOL_SCR+44
  MOVI r2,12
  MUL r3,r1,r2
  LA r4,#SMOL_PLAN
  ADD r4,r4,r3
  ST r4,r0,#SMOL_SCR+43

  ; static GQA context once
  LA r6,#SMOL_GQACTX
  LA r1,#GQN_MAGIC
  ST r1,r6,0
  LD r1,r0,#SMOL_SCR+80
  ST r1,r6,1
  MOVI r1,9
  ST r1,r6,2
  MOVI r1,3
  ST r1,r6,3
  MOVI r1,64
  ST r1,r6,4
  MOVI r1,576
  ST r1,r6,5
  LA r1,#SMOL_EPS
  ST r1,r6,6
  LD r1,r0,#SMOL_SCR+82
  ST r1,r6,7
  LA r1,#SMOL_WQARR
  ST r1,r6,9
  LA r1,#SMOL_WKARR
  ST r1,r6,10
  LA r1,#SMOL_WVARR
  ST r1,r6,11
  MOVI r1,64
  ST r1,r6,13
  MOVI r1,18
  ST r1,r6,14
  MOVI r1,576
  ST r1,r6,15
  MOVI r1,18
  ST r1,r6,16
  LA r1,#SMOL_XNORM
  ST r1,r6,17
  LA r1,#SMOL_QBUF
  ST r1,r6,18
  LA r1,#SMOL_KBUF
  ST r1,r6,19
  LA r1,#SMOL_VBUF
  ST r1,r6,20
  LA r1,#SMOL_CTXB
  ST r1,r6,21
  LA r1,#SMOL_CONCAT
  ST r1,r6,22
  LA r1,#SMOL_OUTB
  ST r1,r6,23
  LD r1,r0,#SMOL_SCR+83
  ST r1,r6,39
  LD r1,r0,#SMOL_SCR+81
  ST r1,r6,40

  ; per-layer GQA fields
  LD r4,r0,#SMOL_SCR+43
  LA r6,#SMOL_GQACTX
  LD r1,r4,7
  ST r1,r6,8
  LD r1,r4,3
  ST r1,r6,12
  ; Wq[9]
  LD r8,r4,0
  MOVI r10,5760
  MOVI r9,0x4000
  SHL r9,r9,16
  CMP r8,r9
  MOVI[GE] r10,25600
  LA r7,#SMOL_WQARR
  MOVI r1,0
sml_wq:
  MOVI r2,9
  CMP r1,r2
  JMP[GE] @sml_wqd
  MUL r3,r1,r10
  ADD r3,r8,r3
  ST r3,r7,0
  ADD r1,r1,r13
  ADD r7,r7,r13
  JMP @sml_wq
sml_wqd:
  ; Wk[3]
  LD r8,r4,1
  MOVI r10,5760
  MOVI r9,0x4000
  SHL r9,r9,16
  CMP r8,r9
  MOVI[GE] r10,25600
  LA r7,#SMOL_WKARR
  MOVI r1,0
sml_wk:
  MOVI r2,3
  CMP r1,r2
  JMP[GE] @sml_wkd
  MUL r3,r1,r10
  ADD r3,r8,r3
  ST r3,r7,0
  ADD r1,r1,r13
  ADD r7,r7,r13
  JMP @sml_wk
sml_wkd:
  ; Wv[3]
  LD r8,r4,2
  MOVI r10,5760
  MOVI r9,0x4000
  SHL r9,r9,16
  CMP r8,r9
  MOVI[GE] r10,25600
  LA r7,#SMOL_WVARR
  MOVI r1,0
sml_wv:
  MOVI r2,3
  CMP r1,r2
  JMP[GE] @sml_wvd
  MUL r3,r1,r10
  ADD r3,r8,r3
  ST r3,r7,0
  ADD r1,r1,r13
  ADD r7,r7,r13
  JMP @sml_wv
sml_wvd:
  LA r1,#SMOL_GQACTX
  CALL @nmod_gqa
  CMP r1,r0
  JMP[NE] @sml_fail
  MOVI r1,0
  JMP @sml_out
sml_fail:
  LA r1,0xFFFFFFFF
sml_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

smol_mlp_step:
  ST r15,r14,0
  ADD r14,r14,r13
  CMP r1,r0
  JMP[LT] @smm_fail
  MOVI r2,30
  CMP r1,r2
  JMP[GE] @smm_fail
  ST r1,r0,#SMOL_SCR+44
  MOVI r2,12
  MUL r3,r1,r2
  LA r4,#SMOL_PLAN
  ADD r4,r4,r3
  ST r4,r0,#SMOL_SCR+43

  ; MLP: norm2, gate, up, swiglu, down, residual
  LD r4,r0,#SMOL_SCR+43
  LA r1,#SMOL_X
  LD r2,r4,8
  MOVI r3,576
  LA r4,#SMOL_EPS
  LA r5,#SMOL_XNORM
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @smm_fail

  LD r4,r0,#SMOL_SCR+43
  LD r1,r4,4
  MOVI r2,1536
  MOVI r3,18
  LA r4,#SMOL_XNORM
  LA r5,#SMOL_GATEB
  MOVI r6,5
  LA r7,@nq4_dot32
  CALL @nq_gemv_n
  CMP r1,r0
  JMP[NE] @smm_fail

  LD r4,r0,#SMOL_SCR+43
  LD r1,r4,5
  MOVI r2,1536
  MOVI r3,18
  LA r4,#SMOL_XNORM
  LA r5,#SMOL_UPB
  MOVI r6,5
  LA r7,@nq4_dot32
  CALL @nq_gemv_n
  CMP r1,r0
  JMP[NE] @smm_fail

  LA r1,#SMOL_GATEB
  LA r2,#SMOL_UPB
  MOVI r3,1536
  CALL @nmod_swiglu
  CMP r1,r0
  JMP[NE] @smm_fail
  LD r4,r0,#SMOL_SCR+43
  LD r1,r4,6
  MOVI r2,576
  MOVI r3,48
  LA r4,#SMOL_GATEB
  LA r5,#SMOL_OUTB
  LD r6,r0,#SMOL_SCR+43
  LD r6,r6,9
  LA r7,@nq4_dot32
  CALL @nq_gemv_n
  CMP r1,r0
  JMP[NE] @smm_fail
  LA r1,#SMOL_X
  LA r2,#SMOL_OUTB
  MOVI r3,576
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @smm_fail

  MOVI r1,0
  JMP @smm_out
smm_fail:
  LA r1,0xFFFFFFFF
smm_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; smol_copy_words r1=src r2=dst r3=count.
smol_copy_words:
  MOVI r4,0
smcw_l:
  CMP r4,r3
  JMP[GE] @smcw_d
  ADD r5,r1,r4
  LD r6,r5,0
  ADD r5,r2,r4
  ST r6,r5,0
  ADD r4,r4,r13
  JMP @smcw_l
smcw_d:
  RET

; smol_mlp_step_n r1=layer r2=x_base r3=n -> 0/-1.  Per-token MLP using the
; single-token core, with a copy through SMOL_X.
smol_mlp_step_n:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#SMOL_SCR+84
  ST r2,r0,#SMOL_SCR+85
  ST r3,r0,#SMOL_SCR+86
  ; save token 0's x (SMOL_X aliases x_base+0)
  LD r1,r0,#SMOL_SCR+85
  LA r2,#SMOL_MLPSAVE
  MOVI r3,576
  CALL @smol_copy_words
  ; process tokens 1..n-1
  MOVI r1,1
  ST r1,r0,#SMOL_SCR+87
smmn_l:
  LD r1,r0,#SMOL_SCR+87
  LD r2,r0,#SMOL_SCR+86
  CMP r1,r2
  JMP[GE] @smmn_t0
  MOVI r2,576
  MUL r3,r1,r2
  LD r4,r0,#SMOL_SCR+85
  ADD r4,r4,r3
  ST r4,r0,#SMOL_SCR+88
  LD r1,r0,#SMOL_SCR+88
  LA r2,#SMOL_X
  MOVI r3,576
  CALL @smol_copy_words
  LD r1,r0,#SMOL_SCR+84
  CALL @smol_mlp_step
  CMP r1,r0
  JMP[NE] @smmn_fail
  LA r1,#SMOL_X
  LD r2,r0,#SMOL_SCR+88
  MOVI r3,576
  CALL @smol_copy_words
  LD r1,r0,#SMOL_SCR+87
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+87
  JMP @smmn_l
smmn_t0:
  LA r1,#SMOL_MLPSAVE
  LA r2,#SMOL_X
  MOVI r3,576
  CALL @smol_copy_words
  LD r1,r0,#SMOL_SCR+84
  CALL @smol_mlp_step
  CMP r1,r0
  JMP[NE] @smmn_fail
  LA r1,#SMOL_X
  LD r2,r0,#SMOL_SCR+85
  MOVI r3,576
  CALL @smol_copy_words
  MOVI r1,0
  JMP @smmn_out
smmn_fail:
  LA r1,0xFFFFFFFF
smmn_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; smol_forward_n r1=token word ptr r2=n r3=logits -> top1 id or -1.
; Prefill-only (causal within this window), n<=4 with the current workspace.
smol_forward_n:
  ST r15,r14,0
  ADD r14,r14,r13
  CMP r2,r0
  JMP[LE] @smfn_fail
  MOVI r4,4
  CMP r2,r4
  JMP[GT] @smfn_fail
  ST r1,r0,#SMOL_SCR+90
  ST r2,r0,#SMOL_SCR+91
  ST r3,r0,#SMOL_SCR+92
  ST r0,r0,#SMOL_SCR+93
  CALL @nq_ktab_init
smfn_emb:
  LD r1,r0,#SMOL_SCR+93
  LD r2,r0,#SMOL_SCR+91
  CMP r1,r2
  JMP[GE] @smfn_layers
  LD r2,r0,#SMOL_SCR+91
  SUB r2,r2,r13
  SUB r2,r2,r1
  ST r2,r0,#SMOL_SCR+95
  LD r4,r0,#SMOL_SCR+90
  ADD r4,r4,r2
  LD r1,r4,0
  CALL @smol_embed_row
  CMP r1,r0
  JMP[NE] @smfn_fail
  LA r1,#SMOL_X
  LD r2,r0,#SMOL_SCR+95
  MOVI r3,576
  MUL r2,r2,r3
  LA r3,#SMOL_X
  ADD r2,r3,r2
  MOVI r3,576
  CALL @smol_copy_words
  LD r1,r0,#SMOL_SCR+93
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+93
  JMP @smfn_emb
smfn_layers:
  ST r0,r0,#SMOL_SCR+94
smfn_l:
  LD r1,r0,#SMOL_SCR+94
  MOVI r2,30
  CMP r1,r2
  JMP[GE] @smfn_head
  LD r2,r0,#SMOL_SCR+91
  MOVI r3,0
  LA r4,#SMOL_X
  LA r5,#SMOL_ROPETAB
  CALL @smol_gqa_step_n
  CMP r1,r0
  JMP[NE] @smfn_fail
  LD r1,r0,#SMOL_SCR+94
  LA r2,#SMOL_X
  LD r3,r0,#SMOL_SCR+91
  CALL @smol_mlp_step_n
  CMP r1,r0
  JMP[NE] @smfn_fail
  LD r1,r0,#SMOL_SCR+94
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+94
  JMP @smfn_l
smfn_head:
  LD r1,r0,#SMOL_SCR+91
  SUB r1,r1,r13
  MOVI r2,576
  MUL r1,r1,r2
  LA r2,#SMOL_X
  ADD r1,r2,r1
  LA r2,#SMOL_PLAN
  LD r2,r2,#SMOL_O_OUTNORM
  MOVI r3,576
  LA r4,#SMOL_EPS
  LA r5,#SMOL_XNORM
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @smfn_fail
  LA r1,#SMOL_PLAN
  LD r1,r1,#SMOL_O_EMBD
  MOVI r2,49152
  MOVI r3,18
  LA r4,#SMOL_XNORM
  LD r5,r0,#SMOL_SCR+92
  MOVI r6,9
  LA r7,@nq8_dot32
  CALL @nq_gemv_n
  CMP r1,r0
  JMP[NE] @smfn_fail
  LD r1,r0,#SMOL_SCR+92
  MOVI r2,49152
  CALL @nmod_argmax
  MOVI r2,0
  CMP r1,r2
  JMP[LT] @smfn_fail
  JMP @smfn_out
smfn_fail:
  LA r1,0xFFFFFFFF
smfn_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; smol_layer_step r1=layer -> 0/-1 (GQA then MLP).
smol_layer_step:
  ST r15,r14,0
  ADD r14,r14,r13
  CALL @smol_gqa_step
  CMP r1,r0
  JMP[NE] @smlw_fail
  LD r1,r0,#SMOL_SCR+44
  CALL @smol_mlp_step
  CMP r1,r0
  JMP[NE] @smlw_fail
  MOVI r1,0
  JMP @smlw_out
smlw_fail:
  LA r1,0xFFFFFFFF
smlw_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; Incremental decode with a per-layer KV cache.
;   K cache SMOL_KVC, V cache SMOL_KVV; layer stride 0xC000 words,
;   kv-head stride 0x4000 words (256 positions x 64 dims).
.equ SMOL_KVC      0x00500000
.equ SMOL_KVV      0x00668000
.equ SMOL_KV_LAYER 0xC000
.equ SMOL_KV_HEAD  0x4000

; smol_gqa_dec r1=layer r2=pos -> 0/-1.  Project one token, append K/V to the
; cache, attend over positions 0..pos, Wo and residual.
smol_gqa_dec:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#SMOL_SCR+100
  ST r2,r0,#SMOL_SCR+101
  CMP r1,r0
  JMP[LT] @sgd_fail
  MOVI r2,30
  CMP r1,r2
  JMP[GE] @sgd_fail
  MOVI r2,12
  MUL r3,r1,r2
  LA r4,#SMOL_PLAN
  ADD r4,r4,r3
  ST r4,r0,#SMOL_SCR+102
  ; attn norm
  LA r1,#SMOL_X
  LD r2,r4,7
  MOVI r3,576
  LA r4,#SMOL_EPS
  LA r5,#SMOL_XNORM
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @sgd_fail
  ; Wq/Wk/Wv head pointer arrays
  LD r4,r0,#SMOL_SCR+102
  LD r8,r4,0
  MOVI r10,5760
  MOVI r9,0x4000
  SHL r9,r9,16
  CMP r8,r9
  MOVI[GE] r10,25600
  LA r7,#SMOL_WQARR
  MOVI r1,0
sgd_wq:
  MOVI r2,9
  CMP r1,r2
  JMP[GE] @sgd_wqd
  MUL r3,r1,r10
  ADD r3,r8,r3
  ST r3,r7,0
  ADD r1,r1,r13
  ADD r7,r7,r13
  JMP @sgd_wq
sgd_wqd:
  LD r8,r4,1
  MOVI r10,5760
  MOVI r9,0x4000
  SHL r9,r9,16
  CMP r8,r9
  MOVI[GE] r10,25600
  LA r7,#SMOL_WKARR
  MOVI r1,0
sgd_wk:
  MOVI r2,3
  CMP r1,r2
  JMP[GE] @sgd_wkd
  MUL r3,r1,r10
  ADD r3,r8,r3
  ST r3,r7,0
  ADD r1,r1,r13
  ADD r7,r7,r13
  JMP @sgd_wk
sgd_wkd:
  LD r8,r4,2
  MOVI r10,5760
  MOVI r9,0x4000
  SHL r9,r9,16
  CMP r8,r9
  MOVI[GE] r10,25600
  LA r7,#SMOL_WVARR
  MOVI r1,0
sgd_wv:
  MOVI r2,3
  CMP r1,r2
  JMP[GE] @sgd_wvd
  MUL r3,r1,r10
  ADD r3,r8,r3
  ST r3,r7,0
  ADD r1,r1,r13
  ADD r7,r7,r13
  JMP @sgd_wv
sgd_wvd:
  ; Q heads
  ST r0,r0,#SMOL_SCR+103
sgd_q:
  LD r1,r0,#SMOL_SCR+103
  MOVI r2,9
  CMP r1,r2
  JMP[GE] @sgd_kv
  LA r2,#SMOL_WQARR
  ADD r2,r2,r1
  LD r1,r2,0
  MOVI r2,64
  MOVI r3,18
  LA r4,#SMOL_XNORM
  LD r5,r0,#SMOL_SCR+103
  SHL r5,r5,6
  LA r6,#SMOL_QBUF
  ADD r5,r6,r5
  MOVI r6,5
  LA r7,@nq4_dot32
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @sgd_fail
  LD r1,r0,#SMOL_SCR+103
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+103
  JMP @sgd_q
  ; K/V heads
sgd_kv:
  ST r0,r0,#SMOL_SCR+103
sgd_kvl:
  LD r1,r0,#SMOL_SCR+103
  MOVI r2,3
  CMP r1,r2
  JMP[GE] @sgd_rope
  LA r2,#SMOL_WKARR
  ADD r2,r2,r1
  LD r1,r2,0
  MOVI r2,64
  MOVI r3,18
  LA r4,#SMOL_XNORM
  LD r5,r0,#SMOL_SCR+103
  SHL r5,r5,6
  LA r6,#SMOL_KBUF
  ADD r5,r6,r5
  MOVI r6,5
  LA r7,@nq4_dot32
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @sgd_fail
  LD r1,r0,#SMOL_SCR+103
  LA r2,#SMOL_WVARR
  ADD r2,r2,r1
  LD r1,r2,0
  MOVI r2,64
  MOVI r3,18
  LA r4,#SMOL_XNORM
  LD r5,r0,#SMOL_SCR+103
  SHL r5,r5,6
  LA r6,#SMOL_VBUF
  ADD r5,r6,r5
  MOVI r6,5
  LA r7,@nq4_dot32
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @sgd_fail
  LD r1,r0,#SMOL_SCR+103
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+103
  JMP @sgd_kvl
sgd_rope:
  LA r1,#SMOL_QBUF
  MOVI r2,1
  MOVI r3,9
  MOVI r4,64
  LD r5,r0,#SMOL_SCR+101
  LA r6,#SMOL_ROPETAB
  CALL @nmod_rope
  LA r1,#SMOL_KBUF
  MOVI r2,1
  MOVI r3,3
  MOVI r4,64
  LD r5,r0,#SMOL_SCR+101
  LA r6,#SMOL_ROPETAB
  CALL @nmod_rope
  ; append K/V to the cache
  ST r0,r0,#SMOL_SCR+103
sgd_ca:
  LD r1,r0,#SMOL_SCR+103
  MOVI r2,3
  CMP r1,r2
  JMP[GE] @sgd_attn
  ; off = layer*0x18000 + kv*0x8000 + pos*64
  LD r2,r0,#SMOL_SCR+100
  LA r3,0xC000
  MUL r2,r2,r3
  LD r3,r0,#SMOL_SCR+103
  SHL r3,r3,14
  ADD r2,r2,r3
  LD r3,r0,#SMOL_SCR+101
  SHL r3,r3,6
  ADD r2,r2,r3
  ; K
  LA r3,#SMOL_KVC
  ADD r2,r3,r2
  LD r3,r0,#SMOL_SCR+103
  SHL r3,r3,6
  LA r4,#SMOL_KBUF
  ADD r1,r4,r3
  MOVI r3,64
  CALL @smol_copy_words
  ; recompute off for V
  LD r2,r0,#SMOL_SCR+100
  LA r3,0xC000
  MUL r2,r2,r3
  LD r3,r0,#SMOL_SCR+103
  SHL r3,r3,14
  ADD r2,r2,r3
  LD r3,r0,#SMOL_SCR+101
  SHL r3,r3,6
  ADD r2,r2,r3
  LA r3,#SMOL_KVV
  ADD r2,r3,r2
  LD r3,r0,#SMOL_SCR+103
  SHL r3,r3,6
  LA r4,#SMOL_VBUF
  ADD r1,r4,r3
  MOVI r3,64
  CALL @smol_copy_words
  LD r1,r0,#SMOL_SCR+103
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+103
  JMP @sgd_ca
sgd_attn:
  ST r0,r0,#SMOL_SCR+103
sgd_al:
  LD r1,r0,#SMOL_SCR+103
  MOVI r2,9
  CMP r1,r2
  JMP[GE] @sgd_wo
  MOVI r2,3
  DIVU r7,r1,r2
  LD r3,r0,#SMOL_SCR+103
  SHL r3,r3,6
  LA r4,#SMOL_QBUF
  ADD r1,r4,r3
  LD r3,r0,#SMOL_SCR+100
  LA r4,0xC000
  MUL r3,r3,r4
  SHL r4,r7,14
  ADD r3,r3,r4
  LA r4,#SMOL_KVC
  ADD r2,r4,r3
  LA r4,#SMOL_KVV
  ADD r3,r4,r3
  LD r4,r0,#SMOL_SCR+101
  ADD r4,r4,r13
  MOVI r5,64
  LD r6,r0,#SMOL_SCR+103
  SHL r6,r6,6
  LA r7,#SMOL_CTXB
  ADD r6,r7,r6
  CALL @nmod_attn_1
  CMP r1,r0
  JMP[NE] @sgd_fail
  LD r1,r0,#SMOL_SCR+103
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+103
  JMP @sgd_al
sgd_wo:
  LD r4,r0,#SMOL_SCR+102
  LD r1,r4,3
  MOVI r2,576
  MOVI r3,18
  LA r4,#SMOL_CTXB
  LA r5,#SMOL_OUTB
  MOVI r6,5
  LA r7,@nq4_dot32
  CALL @nq_gemv_n
  CMP r1,r0
  JMP[NE] @sgd_fail
  LA r1,#SMOL_X
  LA r2,#SMOL_OUTB
  MOVI r3,576
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @sgd_fail
  MOVI r1,0
  JMP @sgd_out
sgd_fail:
  LA r1,0xFFFFFFFF
sgd_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; smol_decode_step r1=layer r2=pos -> 0/-1.
smol_decode_step:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#SMOL_SCR+106
  CALL @smol_gqa_dec
  CMP r1,r0
  JMP[NE] @sds_fail
  LD r1,r0,#SMOL_SCR+106
  CALL @smol_mlp_step
  CMP r1,r0
  JMP[NE] @sds_fail
  MOVI r1,0
  JMP @sds_out
sds_fail:
  LA r1,0xFFFFFFFF
sds_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; smol_forward_dec r1=token ptr r2=n r3=logits -> top1 or -1.
; Incremental decode: each token visits all layers and appends its K/V.
smol_forward_dec:
  ST r15,r14,0
  ADD r14,r14,r13
  CMP r2,r0
  JMP[LE] @sfd_fail
  ST r1,r0,#SMOL_SCR+112
  ST r2,r0,#SMOL_SCR+113
  ST r3,r0,#SMOL_SCR+114
  ST r0,r0,#SMOL_SCR+110
  CALL @nq_ktab_init
sfd_p:
  LD r1,r0,#SMOL_SCR+110
  LD r2,r0,#SMOL_SCR+113
  CMP r1,r2
  JMP[GE] @sfd_head
  LD r3,r0,#SMOL_SCR+112
  ADD r3,r3,r1
  LD r1,r3,0
  CALL @smol_embed_row
  CMP r1,r0
  JMP[NE] @sfd_fail
  ST r0,r0,#SMOL_SCR+111
sfd_l:
  LD r1,r0,#SMOL_SCR+111
  MOVI r2,30
  CMP r1,r2
  JMP[GE] @sfd_pn
  LD r2,r0,#SMOL_SCR+110
  CALL @smol_decode_step
  CMP r1,r0
  JMP[NE] @sfd_fail
  LD r1,r0,#SMOL_SCR+111
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+111
  JMP @sfd_l
sfd_pn:
  LD r1,r0,#SMOL_SCR+110
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+110
  JMP @sfd_p
sfd_head:
  LA r1,#SMOL_X
  LA r2,#SMOL_PLAN
  LD r2,r2,#SMOL_O_OUTNORM
  MOVI r3,576
  LA r4,#SMOL_EPS
  LA r5,#SMOL_XNORM
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @sfd_fail
  LA r1,#SMOL_PLAN
  LD r1,r1,#SMOL_O_EMBD
  MOVI r2,49152
  MOVI r3,18
  LA r4,#SMOL_XNORM
  LD r5,r0,#SMOL_SCR+114
  MOVI r6,9
  LA r7,@nq8_dot32
  CALL @nq_gemv_n
  CMP r1,r0
  JMP[NE] @sfd_fail
  LD r1,r0,#SMOL_SCR+114
  MOVI r2,49152
  CALL @nmod_argmax
  MOVI r2,0
  CMP r1,r2
  JMP[LT] @sfd_fail
  JMP @sfd_out
sfd_fail:
  LA r1,0xFFFFFFFF
sfd_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; smol_head r1=logits ptr -> top1 id or -1.  Final norm + tied Q8 logits.
smol_head:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#SMOL_SCR+130
  LA r1,#SMOL_X
  LA r2,#SMOL_PLAN
  LD r2,r2,#SMOL_O_OUTNORM
  MOVI r3,576
  LA r4,#SMOL_EPS
  LA r5,#SMOL_XNORM
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @shd_fail
  LA r1,#SMOL_PLAN
  LD r1,r1,#SMOL_O_EMBD
  MOVI r2,49152
  MOVI r3,18
  LA r4,#SMOL_XNORM
  LD r5,r0,#SMOL_SCR+130
  MOVI r6,9
  LA r7,@nq8_dot32
  CALL @nq_gemv_n
  CMP r1,r0
  JMP[NE] @shd_fail
  LD r1,r0,#SMOL_SCR+130
  MOVI r2,49152
  CALL @nmod_argmax
  MOVI r2,0
  CMP r1,r2
  JMP[LT] @shd_fail
  JMP @shd_out
shd_fail:
  LA r1,0xFFFFFFFF
shd_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; smol_generate r1=seed r2=steps r3=token out array -> 0/-1.
; Greedy incremental generation; out[pos] is the token fed at pos.
smol_generate:
  ST r15,r14,0
  ADD r14,r14,r13
  CMP r2,r0
  JMP[LE] @sgn_fail
  MOVI r4,256
  CMP r2,r4
  JMP[GT] @sgn_fail
  ST r1,r0,#SMOL_SCR+131
  ST r2,r0,#SMOL_SCR+132
  ST r3,r0,#SMOL_SCR+133
  ST r0,r0,#SMOL_SCR+134
  ST r1,r0,#SMOL_SCR+135
  CALL @nq_ktab_init
sgn_t:
  LD r1,r0,#SMOL_SCR+134
  LD r2,r0,#SMOL_SCR+132
  CMP r1,r2
  JMP[GE] @sgn_done
  LD r1,r0,#SMOL_SCR+135
  CALL @smol_embed_row
  CMP r1,r0
  JMP[NE] @sgn_fail
  ST r0,r0,#SMOL_SCR+136
sgn_l:
  LD r1,r0,#SMOL_SCR+136
  MOVI r2,30
  CMP r1,r2
  JMP[GE] @sgn_head
  LD r2,r0,#SMOL_SCR+134
  CALL @smol_decode_step
  CMP r1,r0
  JMP[NE] @sgn_fail
  LD r1,r0,#SMOL_SCR+136
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+136
  JMP @sgn_l
sgn_head:
  LD r2,r0,#SMOL_SCR+133
  LD r3,r0,#SMOL_SCR+134
  ADD r2,r2,r3
  LD r1,r0,#SMOL_SCR+135
  ST r1,r2,0
  LD r1,r0,#SMOL_SCR+134
  LD r2,r0,#SMOL_SCR+132
  SUB r2,r2,r13
  CMP r1,r2
  JMP[GE] @sgn_done
  LA r1,#SMOL_LOGITS
  CALL @smol_head
  CMP r1,r0
  JMP[LT] @sgn_fail
  ST r1,r0,#SMOL_SCR+135
  LD r1,r0,#SMOL_SCR+134
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+134
  JMP @sgn_t
sgn_done:
  MOVI r1,0
  JMP @sgn_out
sgn_fail:
  LA r1,0xFFFFFFFF
sgn_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; smol_prefill_token r1=token r2=pos -> 0/-1.  Embed and run all 30 layers,
; appending this token's K/V at pos.  Leaves the final hidden state in SMOL_X.
smol_prefill_token:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#SMOL_SCR+150
  ST r2,r0,#SMOL_SCR+151
  CALL @smol_embed_row
  CMP r1,r0
  JMP[NE] @spt_fail
  MOVI r3,0
spt_l:
  CMP r3,r0
  MOVI r4,30
  CMP r3,r4
  JMP[GE] @spt_done
  ST r3,r0,#SMOL_SCR+152
  ADD r1,r3,r0
  LD r2,r0,#SMOL_SCR+151
  CALL @smol_decode_step
  CMP r1,r0
  JMP[NE] @spt_fail
  LD r3,r0,#SMOL_SCR+152
  ADD r3,r3,r13
  JMP @spt_l
spt_done:
  MOVI r1,0
  JMP @spt_out
spt_fail:
  LA r1,0xFFFFFFFF
spt_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; smol_generate_prompt r1=prompt ids ptr r2=prompt len r3=gen count
;                     r4=out ids ptr -> 0/-1
smol_generate_prompt:
  ST r15,r14,0
  ADD r14,r14,r13
  CMP r2,r0
  JMP[LE] @sgp_fail
  MOVI r5,256
  CMP r2,r5
  JMP[GT] @sgp_fail
  ST r1,r0,#SMOL_SCR+140
  ST r2,r0,#SMOL_SCR+141
  ST r3,r0,#SMOL_SCR+142
  ST r4,r0,#SMOL_SCR+143
  CALL @nq_ktab_init
  MOVI r5,0
sgp_p:
  LD r6,r0,#SMOL_SCR+141
  CMP r5,r6
  JMP[GE] @sgp_pd
  LD r6,r0,#SMOL_SCR+140
  ADD r6,r6,r5
  LD r1,r6,0
  ADD r2,r5,r0
  ST r5,r0,#SMOL_SCR+146
  CALL @smol_prefill_token
  CMP r1,r0
  JMP[NE] @sgp_fail
  LD r5,r0,#SMOL_SCR+146
  ADD r5,r5,r13
  JMP @sgp_p
sgp_pd:
  LA r1,#SMOL_LOGITS
  CALL @smol_head
  CMP r1,r0
  JMP[LT] @sgp_fail
  ST r1,r0,#SMOL_SCR+145
  MOVI r5,0
sgp_g:
  LD r6,r0,#SMOL_SCR+142
  CMP r5,r6
  JMP[GE] @sgp_done
  LD r6,r0,#SMOL_SCR+143
  ADD r6,r6,r5
  LD r1,r0,#SMOL_SCR+145
  ST r1,r6,0
  LD r6,r0,#SMOL_SCR+142
  SUB r6,r6,r13
  CMP r5,r6
  JMP[GE] @sgp_done
  LD r1,r0,#SMOL_SCR+145
  LD r2,r0,#SMOL_SCR+141
  ADD r2,r2,r5
  ST r5,r0,#SMOL_SCR+147
  CALL @smol_prefill_token
  CMP r1,r0
  JMP[NE] @sgp_fail
  LA r1,#SMOL_LOGITS
  CALL @smol_head
  CMP r1,r0
  JMP[LT] @sgp_fail
  ST r1,r0,#SMOL_SCR+145
  LD r5,r0,#SMOL_SCR+147
  ADD r5,r5,r13
  JMP @sgp_g
sgp_done:
  MOVI r1,0
  JMP @sgp_out
sgp_fail:
  LA r1,0xFFFFFFFF
sgp_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; smol_forward1: r1=token id r2=logits word ptr -> top1 id or -1.
smol_forward1:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#SMOL_SCR+201
  ST r2,r0,#SMOL_SCR+202
  LA r3,#SMOL_NATIVE_OK
  CMP r3,r0
  JMP[EQ] @smf_ktab_skip
  CALL @nq_ktab_init
smf_ktab_skip:
  LD r1,r0,#SMOL_SCR+201
  CALL @smol_embed_row
  CMP r1,r0
  JMP[NE] @smf_fail
  ST r0,r0,#SMOL_SCR+200
  MOVI r1,101
  CALL @smf_dbg
smf_l:
  LD r1,r0,#SMOL_SCR+200
  MOVI r2,30
  CMP r1,r2
  JMP[GE] @smf_ld
  CALL @smol_layer_step
  CMP r1,r0
  JMP[NE] @smf_fail
  LD r1,r0,#SMOL_SCR+200
  ADD r1,r1,r13
  ST r1,r0,#SMOL_SCR+200
  JMP @smf_l

smf_ld:
  MOVI r1,76
  CALL @smf_dbg
  LA r1,#SMOL_X
  LA r2,#SMOL_PLAN
  LD r2,r2,#SMOL_O_OUTNORM
  MOVI r3,576
  LA r4,#SMOL_EPS
  LA r5,#SMOL_XNORM
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @smf_fail
  MOVI r1,78
  CALL @smf_dbg

  LA r1,#SMOL_PLAN
  LD r1,r1,#SMOL_O_EMBD
  MOVI r2,49152
  MOVI r3,18
  LA r4,#SMOL_XNORM
  LD r5,r0,#SMOL_SCR+202
  MOVI r6,9
  LA r7,@nq8_dot32
  CALL @nq_gemv_n
  CMP r1,r0
  JMP[NE] @smf_fail
  MOVI r1,81
  CALL @smf_dbg

  LD r1,r0,#SMOL_SCR+202
  MOVI r2,49152
  CALL @nmod_argmax
  MOVI r2,0
  CMP r1,r2
  JMP[LT] @smf_fail
  MOVI r1,65
  CALL @smf_dbg
  JMP @smf_out
smf_fail:
  MOVI r1,70
  CALL @smf_dbg
  LA r1,0xFFFFFFFF
smf_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

smf_dbg:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#SMOL_SCR+203
  LA r2,#SMOL_NATIVE_OK
  CMP r2,r0
  JMP[NE] @smf_dbg_d
  LD r1,r0,#SMOL_SCR+203
  PUTC r1
smf_dbg_d:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

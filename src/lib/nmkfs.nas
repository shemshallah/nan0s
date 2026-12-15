; nmkfs.nas - NaNFS image builder (replaces tools/nmkfs.awk).
;
; nmkfs_run:
;   r1=text char array (one byte per word) r2=text length
;   r3=output byte buffer
;   -> r1=image bytes, r2=error (0 ok)
;
; Layout (32-bit words, emitted as 4 LE bytes each):
;   block0 superblock: [0]=NF_MAGIC [1]=nblocks [2]=free [3]=first data
;                      [4]=text words
;   bitmap from block 1: one word per block (1=used)
;   text from block first: 4 chars/word LE, NUL padded, plus one NUL word
.equ NF_MAGIC_W 1313231665
.equ NM_TEXT  0xF0820
.equ NM_LEN   0xF0821
.equ NM_OUT   0xF0822
.equ NM_NW    0xF0823
.equ NM_ND    0xF0824
.equ NM_NBM   0xF0825
.equ NM_FB    0xF0826
.equ NM_NB    0xF0827
.equ NM_NWORDS 0xF0828

nmkfs_run:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NM_TEXT
  ST r2,r0,#NM_LEN
  ST r3,r0,#NM_OUT
  ; nw = (len+3)/4 + 1
  ADD r1,r2,r0
  MOVI r4,3
  ADD r1,r1,r4
  MOVI r4,4
  DIVU r1,r1,r4
  ADD r1,r1,r13
  ST r1,r0,#NM_NW
  ; nd = (nw+63)/64
  ADD r2,r1,r0
  MOVI r4,63
  ADD r2,r2,r4
  MOVI r4,64
  DIVU r2,r2,r4
  ST r2,r0,#NM_ND
  ; nbm fixed point
  MOVI r3,1
nm_bm:
  ST r3,r0,#NM_NBM
  ADD r4,r13,r3
  ADD r4,r4,r2
  ST r4,r0,#NM_NB
  ; odd -> ++
  MOVI r5,2
  MODU r6,r4,r5
  CMP r6,r0
  JMP[EQ] @nm_even
  ADD r4,r4,r13
  ST r4,r0,#NM_NB
nm_even:
  ; q = ceil(nb/64)
  MOVI r5,63
  ADD r4,r4,r5
  MOVI r5,64
  DIVU r4,r4,r5
  CMP r4,r3
  JMP[EQ] @nm_bmdone
  ADD r3,r4,r0
  JMP @nm_bm
nm_bmdone:
  ; fb = 1+nbm
  ADD r1,r3,r13
  ST r1,r0,#NM_FB
  ; nwords = nb*64
  LD r1,r0,#NM_NB
  MOVI r2,64
  MUL r1,r1,r2
  ST r1,r0,#NM_NWORDS
  ; emit words
  MOVI r10,0
nm_w:
  LD r1,r0,#NM_NWORDS
  CMP r10,r1
  JMP[GE] @nm_done
  MOVI r4,0
  ; word 0: magic
  CMP r10,r0
  JMP[NE] @nm_w1
  MOVI r4,0x5331
  MOVHI r4,0x4E46
  JMP @nm_emit
nm_w1:
  MOVI r5,1
  CMP r10,r5
  JMP[NE] @nm_w2
  LD r4,r0,#NM_NB
  JMP @nm_emit
nm_w2:
  MOVI r5,2
  CMP r10,r5
  JMP[NE] @nm_w3
  LD r4,r0,#NM_NB
  LD r5,r0,#NM_FB
  SUB r4,r4,r5
  LD r5,r0,#NM_ND
  SUB r4,r4,r5
  JMP @nm_emit
nm_w3:
  MOVI r5,3
  CMP r10,r5
  JMP[NE] @nm_w4
  LD r4,r0,#NM_FB
  JMP @nm_emit
nm_w4:
  MOVI r5,4
  CMP r10,r5
  JMP[NE] @nm_bm_word
  LD r4,r0,#NM_NW
  JMP @nm_emit
nm_bm_word:
  ; bitmap word: 64 <= w < 64 + fb + nd
  MOVI r5,64
  CMP r10,r5
  JMP[LT] @nm_zero
  LD r6,r0,#NM_FB
  LD r7,r0,#NM_ND
  ADD r6,r6,r7
  ADD r6,r6,r5       ; 64+fb+nd
  CMP r10,r6
  JMP[GE] @nm_text_word
  MOVI r4,1
  JMP @nm_emit
nm_text_word:
  ; text starts at 64*fb
  LD r6,r0,#NM_FB
  MOVI r7,64
  MUL r6,r6,r7
  CMP r10,r6
  JMP[LT] @nm_zero
  LD r7,r0,#NM_NW
  ADD r7,r6,r7
  CMP r10,r7
  JMP[GE] @nm_zero
  ; k = w - 64*fb
  SUB r6,r10,r6
  MOVI r7,4
  MUL r6,r6,r7
  LD r8,r0,#NM_TEXT
  LD r9,r0,#NM_LEN
  MOVI r4,0
  ; j=0
  ADD r5,r6,r0
  CMP r5,r9
  JMP[GE] @nm_t1
  ADD r5,r8,r5
  LD r5,r5,0
  BOOL.14 r4,r4,r5
nm_t1:
  ADD r5,r6,r13
  CMP r5,r9
  JMP[GE] @nm_t2
  ADD r5,r8,r5
  LD r5,r5,0
  SHL r5,r5,8
  BOOL.14 r4,r4,r5
nm_t2:
  MOVI r7,2
  ADD r5,r6,r7
  CMP r5,r9
  JMP[GE] @nm_t3
  ADD r5,r8,r5
  LD r5,r5,0
  SHL r5,r5,16
  BOOL.14 r4,r4,r5
nm_t3:
  MOVI r7,3
  ADD r5,r6,r7
  CMP r5,r9
  JMP[GE] @nm_emit
  ADD r5,r8,r5
  LD r5,r5,0
  SHL r5,r5,24
  BOOL.14 r4,r4,r5
  JMP @nm_emit
nm_zero:
  MOVI r4,0
nm_emit:
  ADD r1,r4,r0
  CALL @nmkfs_emit32
  ADD r10,r10,r13
  JMP @nm_w
nm_done:
  LD r1,r0,#NM_NWORDS
  MOVI r2,4
  MUL r1,r1,r2
  MOVI r2,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- nmkfs_emit32 r1=word; appends 4 LE bytes
nmkfs_emit32:
  LD r2,r0,#NM_OUT
  MOVI r3,0
nm_e_l:
  STB r1,r2,0
  SHR r1,r1,8
  ADD r2,r2,r13
  ADD r3,r3,r13
  MOVI r4,4
  CMP r3,r4
  JMP[LT] @nm_e_l
  ST r2,r0,#NM_OUT
  RET

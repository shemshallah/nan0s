; mkimg_bytes.nas - byte-addressed input variants for mkimg.nas.
;
; The original mkimg.nas entry takes text with one character per NaN word,
; which is convenient for embedded fixtures but forces a staging copy when
; the host loads a real file with --load-bytes (four bytes per word).  These
; wrappers parse the packed byte stream in place, so the packer state at
; 0xF0900 is never overlapped by a source staging buffer.
;
; mkimg_notoc_bytes_run:
;   r1=gold text byte address, r2=gold length (0 means zero gold)
;   r3=guest .nan text byte address, r4=guest length
;   r5=boot output word address (66048 bytes)
;   r6=guest output word address (8*LMAX bytes)
;   r7=work table [gby byte words, w0 class words, w1 payload words]
;   -> r1=LMAX r2=error (0 ok, 1 gold, 2 guest, 3 head, 4 size)
.include "mkimg.nas"

mkimg_notoc_bytes_run:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#MK_GOLD
  ST r2,r0,#MK_GLEN
  ST r3,r0,#MK_GUEST
  ST r4,r0,#MK_GULEN
  ST r5,r0,#MK_BOOT
  ST r6,r0,#MK_GOUT
  ST r0,r0,#MK_ERR
  LD r1,r7,0
  ST r1,r0,#MK_GBY
  LD r1,r7,1
  ST r1,r0,#MK_W0
  LD r1,r7,2
  ST r1,r0,#MK_W1

  LD r1,r0,#MK_GLEN
  CMP r1,r0
  JMP[EQ] @mkb_zero_gold
  CALL @mk_parse_gold_bytes
  LD r1,r0,#MK_ERR
  CMP r1,r0
  JMP[NE] @mkb_fail
  JMP @mkb_guest
mkb_zero_gold:
  ST r0,r0,#MK_NGB
mkb_guest:
  CALL @mk_parse_guest_bytes
  LD r1,r0,#MK_ERR
  CMP r1,r0
  JMP[NE] @mkb_fail
  LD r1,r0,#MK_LMAX
  CMP r1,r0
  JMP[EQ] @mkb_err_guest
  CALL @mk_make_boot
  CALL @mk_make_guest
  LD r1,r0,#MK_LMAX
  LD r2,r0,#MK_ERR
  JMP @mkb_ret
mkb_err_guest:
  MOVI r1,2
  ST r1,r0,#MK_ERR
mkb_fail:
  MOVI r1,0
  LD r2,r0,#MK_ERR
mkb_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- gold hex bytes -> byte words
mk_parse_gold_bytes:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r10,r0,#MK_GOLD
  LD r1,r0,#MK_GLEN
  ADD r11,r10,r1
  LD r12,r0,#MK_GBY
  MOVI r9,0            ; byte count
  MOVI r8,0            ; pending high nibble flag
  MOVI r7,0            ; pending nibble
mgb_l:
  CMP r10,r11
  JMP[GE] @mgb_done
  LDB r6,r10,0
  ADDI r10,r10,1
  MOVI r1,59
  CMP r6,r1
  JMP[NE] @mgb_not_comment
mgb_skip:
  CMP r10,r11
  JMP[GE] @mgb_done
  LDB r6,r10,0
  ADDI r10,r10,1
  MOVI r1,10
  CMP r6,r1
  JMP[NE] @mgb_skip
  JMP @mgb_l
mgb_not_comment:
  MOVI r1,32
  CMP r6,r1
  JMP[EQ] @mgb_l
  MOVI r1,9
  CMP r6,r1
  JMP[EQ] @mgb_l
  MOVI r1,13
  CMP r6,r1
  JMP[EQ] @mgb_l
  MOVI r1,10
  CMP r6,r1
  JMP[EQ] @mgb_l
  ADD r1,r6,r0
  CALL @mk_hexval
  MOVI r2,65535
  SHL r2,r2,16
  MOVI r3,65535
  BOOL.14 r2,r2,r3
  CMP r1,r2
  JMP[EQ] @mgb_bad
  CMP r8,r0
  JMP[NE] @mgb_low
  ADD r7,r1,r0
  MOVI r8,1
  JMP @mgb_l
mgb_low:
  SHL r7,r7,4
  BOOL.14 r7,r7,r1
  ADD r1,r12,r9
  ST r7,r1,0
  ADD r9,r9,r13
  MOVI r8,0
  JMP @mgb_l
mgb_bad:
  MOVI r1,1
  ST r1,r0,#MK_ERR
  JMP @mgb_out
mgb_done:
  ST r9,r0,#MK_NGB
mgb_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- guest .nan text bytes -> class/payload arrays
mk_parse_guest_bytes:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r10,r0,#MK_GUEST
  LD r1,r0,#MK_GULEN
  ADD r11,r10,r1
  MOVI r12,0
mgpb_line:
  CMP r10,r11
  JMP[GE] @mgpb_done
  ADD r1,r10,r0
  ADD r2,r11,r0
  LD r3,r0,#MK_LINE
  MOVI r4,#MK_LINECAP
  CALL @mk_line_bytes
  ADD r10,r1,r0
  ; strip CR
  CMP r2,r0
  JMP[EQ] @mgpb_line
  LD r3,r0,#MK_LINE
  SUB r5,r2,r13
  ADD r5,r3,r5
  LD r6,r5,0
  MOVI r7,13
  CMP r6,r7
  JMP[NE] @mgpb_nocr
  SUB r2,r2,r13
mgpb_nocr:
  ; trim leading
  MOVI r4,0
mgpb_lt:
  CMP r4,r2
  JMP[GE] @mgpb_line
  ADD r5,r3,r4
  LD r6,r5,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @mgpb_ltn
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @mgpb_lt_done
mgpb_ltn:
  ADD r4,r4,r13
  JMP @mgpb_lt
mgpb_lt_done:
  ; comment cut
  ADD r8,r4,r0
mgpb_cs:
  CMP r8,r2
  JMP[GE] @mgpb_cut
  ADD r5,r3,r8
  LD r6,r5,0
  MOVI r7,59
  CMP r6,r7
  JMP[EQ] @mgpb_cut
  ADD r8,r8,r13
  JMP @mgpb_cs
mgpb_cut:
  ; trim trailing
mgpb_rt:
  CMP r8,r4
  JMP[LE] @mgpb_line
  SUB r5,r8,r13
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @mgpb_rtn
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @mgpb_trimmed
mgpb_rtn:
  ADD r8,r5,r0
  JMP @mgpb_rt
mgpb_trimmed:
  ; .org 0xHEX sets the absolute guest word index (NPG1 store placement)
  ADD r5,r3,r4
  LD r6,r5,0
  MOVI r7,46
  CMP r6,r7
  JMP[NE] @mgpb_notorg
  LD r6,r5,1
  MOVI r7,111
  CMP r6,r7
  JMP[NE] @mgpb_notorg
  LD r6,r5,2
  MOVI r7,114
  CMP r6,r7
  JMP[NE] @mgpb_notorg
  LD r6,r5,3
  MOVI r7,103
  CMP r6,r7
  JMP[NE] @mgpb_notorg
  ADDI r5,r5,4
mgpb_oskip:
  CMP r5,r8
  JMP[GE] @mgpb_bad
  LD r6,r5,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @mgpb_onext
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @mgpb_onum
mgpb_onext:
  ADDI r5,r5,1
  JMP @mgpb_oskip
mgpb_onum:
  LD r6,r5,0
  MOVI r7,48
  CMP r6,r7
  JMP[NE] @mgpb_hexdig
  LD r6,r5,1
  MOVI r7,120
  CMP r6,r7
  JMP[EQ] @mgpb_hexmark
  MOVI r7,88
  CMP r6,r7
  JMP[NE] @mgpb_hexdig
mgpb_hexmark:
  ADDI r5,r5,2
mgpb_hexdig:
  MOVI r9,0
mgpb_hl:
  CMP r5,r8
  JMP[GE] @mgpb_hdone
  LD r1,r5,0
  CALL @mk_hexval
  MOVI r2,65535
  SHL r2,r2,16
  MOVI r3,65535
  BOOL.14 r2,r2,r3
  CMP r1,r2
  JMP[EQ] @mgpb_bad
  SHL r9,r9,4
  BOOL.14 r9,r9,r1
  ADDI r5,r5,1
  JMP @mgpb_hl
mgpb_hdone:
  LA r2,0x7FFFFF
  CMP r9,r2
  JMP[GT] @mgpb_bad
  CMP r9,r12
  JMP[LT] @mgpb_bad
  ADD r12,r9,r0
  JMP @mgpb_line
mgpb_notorg:
  ; token 1
  ADD r5,r4,r0
mgpb_t1:
  CMP r5,r8
  JMP[GE] @mgpb_line
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,95
  CMP r6,r7
  JMP[EQ] @mgpb_t1d
  ADD r5,r5,r13
  JMP @mgpb_t1
mgpb_t1d:
  SUB r6,r5,r4
  ST r6,r0,#MK_L1
  ADD r6,r3,r4
  ST r6,r0,#MK_T1
  ADD r4,r5,r13
  ADD r5,r4,r0
mgpb_t2:
  CMP r5,r8
  JMP[GE] @mgpb_line
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,95
  CMP r6,r7
  JMP[EQ] @mgpb_t2d
  ADD r5,r5,r13
  JMP @mgpb_t2
mgpb_t2d:
  SUB r6,r5,r4
  ST r6,r0,#MK_L2
  ADD r6,r3,r4
  ST r6,r0,#MK_T2
  ADD r4,r5,r13
  ADD r5,r4,r0
mgpb_t3:
  CMP r5,r8
  JMP[GE] @mgpb_t3d
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @mgpb_t3d
  MOVI r7,9
  CMP r6,r7
  JMP[EQ] @mgpb_t3d
  ADD r5,r5,r13
  JMP @mgpb_t3
mgpb_t3d:
  SUB r6,r5,r4
  ST r6,r0,#MK_L3
  ADD r6,r3,r4
  ST r6,r0,#MK_T3
  ; near
  LD r1,r0,#MK_T1
  LD r2,r0,#MK_L1
  CALL @mk_hex
  CALL @mk_head_near
  ST r1,r0,#MK_NEAR
  ; payload (0xFFFFFFFF is a valid payload; mk_hex reports parse errors in r2)
  LD r1,r0,#MK_T2
  LD r2,r0,#MK_L2
  CALL @mk_hex
  CMP r2,r0
  JMP[NE] @mgp_bad
  ST r1,r0,#MK_PAY
  ; far
  LD r1,r0,#MK_T3
  LD r2,r0,#MK_L3
  CALL @mk_hex
  CALL @mk_head_far
  ST r1,r0,#MK_FAR
  ; any -1?
  LD r1,r0,#MK_NEAR
  CALL @mk_isneg
  CMP r1,r0
  JMP[NE] @mgpb_bad
  LD r1,r0,#MK_FAR
  CALL @mk_isneg
  CMP r1,r0
  JMP[NE] @mgpb_bad
  ; class = near*4 + far
  LD r2,r0,#MK_NEAR
  SHL r2,r2,2
  LD r3,r0,#MK_FAR
  BOOL.14 r2,r2,r3
  LD r4,r0,#MK_W0
  ADD r4,r4,r12
  ST r2,r4,0
  LD r4,r0,#MK_W1
  ADD r4,r4,r12
  LD r5,r0,#MK_PAY
  ST r5,r4,0
  ADD r12,r12,r13
  JMP @mgpb_line
mgpb_bad:
  MOVI r1,3
  ST r1,r0,#MK_ERR
  JMP @mgpb_out
mgpb_done:
  ST r12,r0,#MK_PARSED
  MOVI r1,4096
  CMP r12,r1
  JMP[GE] @mgpb_keep
  ADD r12,r1,r0
mgpb_keep:
  ST r12,r0,#MK_LMAX
mgpb_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; mk_line_bytes: r1=cur byte r2=end byte r3=buf word r4=cap -> r1=newcur r2=len
mk_line_bytes:
  ADD r9,r3,r0
  MOVI r5,0
mlb_l:
  CMP r1,r2
  JMP[GE] @mlb_done
  LDB r6,r1,0
  ADDI r1,r1,1
  MOVI r7,10
  CMP r6,r7
  JMP[EQ] @mlb_done
  CMP r5,r4
  JMP[GE] @mlb_l
  ADD r7,r9,r5
  ST r6,r7,0
  ADD r5,r5,r13
  JMP @mlb_l
mlb_done:
  ADD r2,r5,r0
  RET

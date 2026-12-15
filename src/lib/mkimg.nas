; mkimg.nas - NaN-native image packer, NOTOC path (replaces mkimg.awk -v NOTOC=1).
;
; mkimg_notoc_run:
;   r1=gold text chars r2=gold length
;   r3=guest .nan text chars r4=guest length
;   r5=boot output bytes (66048) r6=guest output bytes (8*LMAX)
;   r7=work table: [gby byte words, w0 class words, w1 payload words]
;   -> r1=LMAX r2=error (0 ok, 1 gold, 2 guest, 3 head, 4 size)
;
; Output matches mkimg.awk: bytes 0..511 boot, 512..66047 gold padded to
; zero, LMAX LE32 at 504..507, then guest words as
;   far-head hi,lo | payload LE32 | near-head lo,hi.
.equ MK_GOLD  0xF0900
.equ MK_GLEN  0xF0901
.equ MK_GUEST 0xF0902
.equ MK_GULEN 0xF0903
.equ MK_BOOT  0xF0904
.equ MK_GOUT  0xF0905
.equ MK_GBY   0xF0906
.equ MK_W0    0xF0907
.equ MK_W1    0xF0908
.equ MK_LMAX  0xF0909
.equ MK_NGB   0xF090A
.equ MK_ERR   0xF090B
.equ MK_T1    0xF090C
.equ MK_T2    0xF090D
.equ MK_T3    0xF090E
.equ MK_L1    0xF090F
.equ MK_L2    0xF0910
.equ MK_L3    0xF0911
.equ MK_PARSED 0xF0915
.equ MK_NEAR  0xF0912
.equ MK_PAY   0xF0913
.equ MK_FAR   0xF0914
.equ MK_LINE  0xF0A00
.equ MK_LINECAP 256

mkimg_notoc_run:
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

  CALL @mk_parse_gold
  LD r1,r0,#MK_ERR
  CMP r1,r0
  JMP[NE] @mk_fail
  CALL @mk_parse_guest
  LD r1,r0,#MK_ERR
  CMP r1,r0
  JMP[NE] @mk_fail
  LD r1,r0,#MK_LMAX
  CMP r1,r0
  JMP[EQ] @mk_err_guest
  CALL @mk_make_boot
  CALL @mk_make_guest
  LD r1,r0,#MK_LMAX
  LD r2,r0,#MK_ERR
  JMP @mk_ret
mk_err_guest:
  MOVI r1,2
  ST r1,r0,#MK_ERR
mk_fail:
  MOVI r1,0
  LD r2,r0,#MK_ERR
mk_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- gold hex text -> byte words
mk_parse_gold:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r10,r0,#MK_GOLD
  LD r1,r0,#MK_GLEN
  ADD r11,r10,r1
  LD r12,r0,#MK_GBY
  MOVI r9,0            ; byte count
  MOVI r8,0            ; pending high nibble flag
  MOVI r7,0            ; pending nibble
mg_l:
  CMP r10,r11
  JMP[GE] @mg_done
  LD r6,r10,0
  ADD r10,r10,r13
  MOVI r1,59
  CMP r6,r1
  JMP[NE] @mg_not_comment
mg_skip:
  CMP r10,r11
  JMP[GE] @mg_done
  LD r6,r10,0
  ADD r10,r10,r13
  MOVI r1,10
  CMP r6,r1
  JMP[NE] @mg_skip
  JMP @mg_l
mg_not_comment:
  MOVI r1,32
  CMP r6,r1
  JMP[EQ] @mg_l
  MOVI r1,9
  CMP r6,r1
  JMP[EQ] @mg_l
  MOVI r1,13
  CMP r6,r1
  JMP[EQ] @mg_l
  MOVI r1,10
  CMP r6,r1
  JMP[EQ] @mg_l
  ADD r1,r6,r0
  CALL @mk_hexval
  MOVI r2,65535
  SHL r2,r2,16
  MOVI r3,65535
  BOOL.14 r2,r2,r3
  CMP r1,r2
  JMP[EQ] @mg_bad
  CMP r8,r0
  JMP[NE] @mg_low
  ADD r7,r1,r0
  MOVI r8,1
  JMP @mg_l
mg_low:
  SHL r7,r7,4
  BOOL.14 r7,r7,r1
  ADD r1,r12,r9
  ST r7,r1,0
  ADD r9,r9,r13
  MOVI r8,0
  JMP @mg_l
mg_bad:
  MOVI r1,1
  ST r1,r0,#MK_ERR
  JMP @mg_out
mg_done:
  ST r9,r0,#MK_NGB
mg_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- guest .nan text -> class/payload arrays
mk_parse_guest:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r10,r0,#MK_GUEST
  LD r1,r0,#MK_GULEN
  ADD r11,r10,r1
  MOVI r12,0
mgp_line:
  CMP r10,r11
  JMP[GE] @mgp_done
  ADD r1,r10,r0
  ADD r2,r11,r0
  LD r3,r0,#MK_LINE
  MOVI r4,#MK_LINECAP
  CALL @mk_line
  ADD r10,r1,r0
  ; strip CR
  CMP r2,r0
  JMP[EQ] @mgp_line
  LD r3,r0,#MK_LINE
  SUB r5,r2,r13
  ADD r5,r3,r5
  LD r6,r5,0
  MOVI r7,13
  CMP r6,r7
  JMP[NE] @mgp_nocr
  SUB r2,r2,r13
mgp_nocr:
  ; trim leading
  MOVI r4,0
mgp_lt:
  CMP r4,r2
  JMP[GE] @mgp_line
  ADD r5,r3,r4
  LD r6,r5,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @mgp_ltn
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @mgp_lt_done
mgp_ltn:
  ADD r4,r4,r13
  JMP @mgp_lt
mgp_lt_done:
  ; comment cut
  ADD r8,r4,r0
mgp_cs:
  CMP r8,r2
  JMP[GE] @mgp_cut
  ADD r5,r3,r8
  LD r6,r5,0
  MOVI r7,59
  CMP r6,r7
  JMP[EQ] @mgp_cut
  ADD r8,r8,r13
  JMP @mgp_cs
mgp_cut:
  ; trim trailing
mgp_rt:
  CMP r8,r4
  JMP[LE] @mgp_line
  SUB r5,r8,r13
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @mgp_rtn
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @mgp_trimmed
mgp_rtn:
  ADD r8,r5,r0
  JMP @mgp_rt
mgp_trimmed:
  ; token 1
  ADD r5,r4,r0
mgp_t1:
  CMP r5,r8
  JMP[GE] @mgp_line
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,95
  CMP r6,r7
  JMP[EQ] @mgp_t1d
  ADD r5,r5,r13
  JMP @mgp_t1
mgp_t1d:
  SUB r6,r5,r4
  ST r6,r0,#MK_L1
  ADD r6,r3,r4
  ST r6,r0,#MK_T1
  ADD r4,r5,r13
  ADD r5,r4,r0
mgp_t2:
  CMP r5,r8
  JMP[GE] @mgp_line
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,95
  CMP r6,r7
  JMP[EQ] @mgp_t2d
  ADD r5,r5,r13
  JMP @mgp_t2
mgp_t2d:
  SUB r6,r5,r4
  ST r6,r0,#MK_L2
  ADD r6,r3,r4
  ST r6,r0,#MK_T2
  ADD r4,r5,r13
  ADD r5,r4,r0
mgp_t3:
  CMP r5,r8
  JMP[GE] @mgp_t3d
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @mgp_t3d
  MOVI r7,9
  CMP r6,r7
  JMP[EQ] @mgp_t3d
  ADD r5,r5,r13
  JMP @mgp_t3
mgp_t3d:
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
  JMP[NE] @mgp_bad
  LD r1,r0,#MK_FAR
  CALL @mk_isneg
  CMP r1,r0
  JMP[NE] @mgp_bad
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
  JMP @mgp_line
mgp_bad:
  MOVI r1,3
  ST r1,r0,#MK_ERR
  JMP @mgp_out
mgp_done:
  ST r12,r0,#MK_PARSED
  MOVI r1,4096
  CMP r12,r1
  JMP[GE] @mgp_keep
  ADD r12,r1,r0
mgp_keep:
  ST r12,r0,#MK_LMAX
mgp_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; mk_isneg: r1=value -> r1=1 if 0xFFFFFFFF
mk_isneg:
  MOVI r2,65535
  SHL r2,r2,16
  MOVI r3,65535
  BOOL.14 r2,r2,r3
  CMP r1,r2
  JMP[EQ] @min_yes
  MOVI r1,0
  RET
min_yes:
  MOVI r1,1
  RET

; mk_line: r1=cur r2=end r3=buf r4=cap -> r1=newcur r2=len
mk_line:
  ADD r9,r3,r0
  MOVI r5,0
ml_l:
  CMP r1,r2
  JMP[GE] @ml_done
  LD r6,r1,0
  ADD r1,r1,r13
  MOVI r7,10
  CMP r6,r7
  JMP[EQ] @ml_done
  CMP r5,r4
  JMP[GE] @ml_l
  ADD r7,r9,r5
  ST r6,r7,0
  ADD r5,r5,r13
  JMP @ml_l
ml_done:
  ADD r2,r5,r0
  RET

; ---- boot image: gold bytes then zero pad; LMAX at 504..507
mk_make_boot:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r10,r0,#MK_GBY
  LD r11,r0,#MK_BOOT
  LA r12,66048
  MOVI r9,0
mb_l:
  CMP r9,r12
  JMP[GE] @mb_done
  MOVI r4,0
  LD r5,r0,#MK_NGB
  CMP r9,r5
  JMP[GE] @mb_store
  ADD r6,r10,r9
  LD r4,r6,0
mb_store:
  ADD r6,r11,r9
  STB r4,r6,0
  ADD r9,r9,r13
  JMP @mb_l
mb_done:
  LD r1,r0,#MK_LMAX
  LD r2,r0,#MK_BOOT
  MOVI r3,504
  ADD r2,r2,r3
  MOVI r3,255
  BOOL.8 r4,r1,r3
  STB r4,r2,0
  SHR r4,r1,8
  BOOL.8 r4,r4,r3
  STB r4,r2,1
  SHR r4,r1,16
  BOOL.8 r4,r4,r3
  STB r4,r2,2
  SHR r4,r1,24
  BOOL.8 r4,r4,r3
  STB r4,r2,3
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- guest image: 8 bytes per word
mk_make_guest:
  MOVI r10,0
mg_l2:
  LD r1,r0,#MK_LMAX
  CMP r10,r1
  JMP[GE] @mg_done2
  LD r1,r0,#MK_PARSED
  CMP r10,r1
  JMP[GE] @mg_next_word
  MOVI r4,8
  MUL r4,r10,r4
  LD r5,r0,#MK_GOUT
  ADD r5,r5,r4
  LD r6,r0,#MK_W0
  ADD r6,r6,r10
  LD r6,r6,0
  LD r7,r0,#MK_W1
  ADD r7,r7,r10
  LD r7,r7,0
  MOVI r4,3
  BOOL.8 r2,r6,r4
  LA r3,@mk_heads
  ADD r3,r3,r2
  LD r3,r3,0
  SHR r2,r3,8
  STB r2,r5,0
  MOVI r4,255
  BOOL.8 r2,r3,r4
  STB r2,r5,1
  BOOL.8 r2,r7,r4
  STB r2,r5,2
  SHR r2,r7,8
  BOOL.8 r2,r2,r4
  STB r2,r5,3
  SHR r2,r7,16
  BOOL.8 r2,r2,r4
  STB r2,r5,4
  SHR r2,r7,24
  BOOL.8 r2,r2,r4
  STB r2,r5,5
  SHR r2,r6,2
  LA r3,@mk_heads
  ADD r3,r3,r2
  LD r3,r3,0
  BOOL.8 r2,r3,r4
  STB r2,r5,6
  SHR r2,r3,8
  STB r2,r5,7
mg_next_word:
  ADD r10,r10,r13
  JMP @mg_l2
mg_done2:
  RET

; ---- mk_hexval: char -> nibble or 0xFFFFFFFF
mk_hexval:
  MOVI r2,48
  CMP r1,r2
  JMP[LT] @mhv_alpha
  MOVI r2,57
  CMP r1,r2
  JMP[GT] @mhv_alpha
  MOVI r2,48
  SUB r1,r1,r2
  RET
mhv_alpha:
  MOVI r2,65
  CMP r1,r2
  JMP[LT] @mhv_lower
  MOVI r2,70
  CMP r1,r2
  JMP[GT] @mhv_lower
  MOVI r2,55
  SUB r1,r1,r2
  RET
mhv_lower:
  MOVI r2,97
  CMP r1,r2
  JMP[LT] @mhv_bad
  MOVI r2,102
  CMP r1,r2
  JMP[GT] @mhv_bad
  MOVI r2,87
  SUB r1,r1,r2
  RET
mhv_bad:
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
  RET

; ---- mk_hex: r1=ptr r2=len -> value or -1
mk_hex:
  ST r15,r14,0
  ADD r14,r14,r13
  MOVI r3,0
  MOVI r4,0
  ADD r7,r1,r0
  ADD r8,r2,r0
mh_l:
  CMP r4,r8
  JMP[GE] @mh_done
  ADD r5,r7,r4
  LD r1,r5,0
  CALL @mk_hexval
  MOVI r2,65535
  SHL r2,r2,16
  MOVI r6,65535
  BOOL.14 r2,r2,r6
  CMP r1,r2
  JMP[EQ] @mh_bad
  SHL r3,r3,4
  BOOL.14 r3,r3,r1
  ADD r4,r4,r13
  JMP @mh_l
mh_done:
  ADD r1,r3,r0
  MOVI r2,0
  JMP @mh_ret
mh_bad:
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
  MOVI r2,1
mh_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- head text -> near/far index
mk_head_near:
  MOVI r2,0x7FF1
  CMP r1,r2
  JMP[EQ] @mhn0
  MOVI r2,0xFFF1
  CMP r1,r2
  JMP[EQ] @mhn1
  MOVI r2,0x7FF8
  CMP r1,r2
  JMP[EQ] @mhn2
  MOVI r2,0xFFF8
  CMP r1,r2
  JMP[EQ] @mhn3
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
  RET
mhn0:
  MOVI r1,0
  RET
mhn1:
  MOVI r1,1
  RET
mhn2:
  MOVI r1,2
  RET
mhn3:
  MOVI r1,3
  RET

mk_head_far:
  MOVI r2,0xF17F
  CMP r1,r2
  JMP[EQ] @mhf0
  MOVI r2,0xF1FF
  CMP r1,r2
  JMP[EQ] @mhf1
  MOVI r2,0xF87F
  CMP r1,r2
  JMP[EQ] @mhf2
  MOVI r2,0xF8FF
  CMP r1,r2
  JMP[EQ] @mhf3
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
  RET
mhf0:
  MOVI r1,0
  RET
mhf1:
  MOVI r1,1
  RET
mhf2:
  MOVI r1,2
  RET
mhf3:
  MOVI r1,3
  RET

mk_heads:
 .word 0x7FF1,0xFFF1,0x7FF8,0xFFF8

; nanrun.nas - load a .nan text word image into raw NaN words.
;
; The source is packed text (one byte per character in guest memory), as
; returned by bare_fs_load or --load-bytes.  Each non-comment line is
;   NEAR_PAYLOAD_FAR   ; optional comment
; where NEAR and FAR are the four-character head texts from mkimg.awk and
; PAYLOAD is eight hex digits.  The output is the canonical 8-byte word:
;   far head hi,lo | payload LE32 | near head lo,hi
; which n16i loads with LDN/LD.
;
; nanrun_load r1=source byte address r2=length r3=dest byte address
;             r4=max words -> r1=word count r2=error
;   0 ok, 1 empty, 2 line too long, 3 bad word, 4 destination full.
.equ NR_STATE 0x1E0000              ; word scratch below NS_BASE
.equ NR_LINE  0x1E0100              ; 4096 word line buffer
.equ NR_DEST  0
.equ NR_MAX   1
.equ NR_ERR   2
.equ NR_T1    3
.equ NR_T2    4
.equ NR_T3    5
.equ NR_NEAR  6
.equ NR_FAR   7
.equ NR_TMP   8
.equ NR_END   9
.equ NR_BASE  10
.equ NR_COUNT 11

nanrun_load:
  ST r15,r14,0
  ADD r14,r14,r13
  LA r10,#NR_STATE
  ST r3,r10,#NR_DEST
  ST r4,r10,#NR_MAX
  ST r0,r10,#NR_ERR
  ST r0,r10,#NR_COUNT
  ADD r11,r1,r0
  ADD r12,r1,r2
nrl_line:
  CMP r11,r12
  JMP[GE] @nrl_done
  ADD r1,r11,r0
  ADD r2,r12,r0
  LA r3,#NR_LINE
  MOVI r4,4096
  CALL @nrl_getline
  ADD r11,r1,r0
  CMP r2,r0
  JMP[EQ] @nrl_line
  ; strip CR
  LA r3,#NR_LINE
  SUB r5,r2,r13
  ADD r5,r3,r5
  LD r6,r5,0
  MOVI r7,13
  CMP r6,r7
  JMP[NE] @nrl_nocr
  SUB r2,r2,r13
nrl_nocr:
  ; trim leading spaces/tabs
  MOVI r4,0
nrl_lt:
  CMP r4,r2
  JMP[GE] @nrl_line
  ADD r5,r3,r4
  LD r6,r5,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @nrl_ltn
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @nrl_lt_done
nrl_ltn:
  ADD r4,r4,r13
  JMP @nrl_lt
nrl_lt_done:
  ; comment cut
  ADD r8,r4,r0
nrl_cs:
  CMP r8,r2
  JMP[GE] @nrl_cut
  ADD r5,r3,r8
  LD r6,r5,0
  MOVI r7,59
  CMP r6,r7
  JMP[EQ] @nrl_cut
  ADD r8,r8,r13
  JMP @nrl_cs
nrl_cut:
  ; trim trailing
nrl_rt:
  CMP r8,r4
  JMP[LE] @nrl_line
  SUB r5,r8,r13
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @nrl_rtn
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @nrl_trimmed
nrl_rtn:
  ADD r8,r5,r0
  JMP @nrl_rt
nrl_trimmed:
  ST r8,r10,#NR_END
  ST r3,r10,#NR_BASE
  ; token 1 (near)
  ADD r5,r4,r0
nrl_t1:
  CMP r5,r8
  JMP[GE] @nrl_bad
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,95
  CMP r6,r7
  JMP[EQ] @nrl_t1d
  ADD r5,r5,r13
  JMP @nrl_t1
nrl_t1d:
  SUB r6,r5,r4
  ADD r1,r3,r4
  ADD r2,r6,r0
  ST r5,r10,#NR_TMP
  CALL @nrl_hex
  CMP r2,r0
  JMP[NE] @nrl_bad
  ADD r1,r7,r0
  CALL @nrl_isneg
  CMP r1,r0
  JMP[NE] @nrl_bad
  ST r7,r10,#NR_T1
  LD r4,r10,#NR_TMP
  ADD r4,r4,r13
  LD r8,r10,#NR_END
  LD r3,r10,#NR_BASE
  ; token 2 (payload)
  ADD r5,r4,r0
nrl_t2:
  CMP r5,r8
  JMP[GE] @nrl_bad
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,95
  CMP r6,r7
  JMP[EQ] @nrl_t2d
  ADD r5,r5,r13
  JMP @nrl_t2
nrl_t2d:
  SUB r6,r5,r4
  ADD r1,r3,r4
  ADD r2,r6,r0
  ST r5,r10,#NR_TMP
  CALL @nrl_hex
  CMP r2,r0
  JMP[NE] @nrl_bad
  ST r7,r10,#NR_T2
  LD r4,r10,#NR_TMP
  ADD r4,r4,r13
  LD r8,r10,#NR_END
  LD r3,r10,#NR_BASE
  ; token 3 (far), ends at space/tab
  ADD r5,r4,r0
nrl_t3:
  CMP r5,r8
  JMP[GE] @nrl_t3d
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @nrl_t3d
  MOVI r7,9
  CMP r6,r7
  JMP[EQ] @nrl_t3d
  ADD r5,r5,r13
  JMP @nrl_t3
nrl_t3d:
  SUB r6,r5,r4
  ADD r1,r3,r4
  ADD r2,r6,r0
  CALL @nrl_hex
  CMP r2,r0
  JMP[NE] @nrl_bad
  ADD r1,r7,r0
  CALL @nrl_isneg
  CMP r1,r0
  JMP[NE] @nrl_bad
  ST r7,r10,#NR_T3
  ; near/far head indices
  LD r1,r10,#NR_T1
  CALL @nrl_head_near
  ST r1,r10,#NR_NEAR
  CALL @nrl_isneg
  CMP r1,r0
  JMP[NE] @nrl_bad
  LD r1,r10,#NR_T3
  CALL @nrl_head_far
  ST r1,r10,#NR_FAR
  CALL @nrl_isneg
  CMP r1,r0
  JMP[NE] @nrl_bad
  ; destination room
  LD r6,r10,#NR_COUNT
  LD r1,r10,#NR_MAX
  CMP r6,r1
  JMP[GE] @nrl_full
  ; class = near*4 + far; STW writes both heads and the payload.
  LD r1,r10,#NR_NEAR
  SHL r1,r1,2
  LD r2,r10,#NR_FAR
  BOOL.14 r1,r1,r2
  ADD r4,r1,r0
  LD r5,r10,#NR_DEST
  SHR r5,r5,2
  ADD r5,r5,r6
  LD r6,r10,#NR_T2
  STW r6,r5,r4
  LD r6,r10,#NR_COUNT
  ADD r6,r6,r13
  ST r6,r10,#NR_COUNT
  JMP @nrl_line

nrl_bad:
  MOVI r1,3
  ST r1,r10,#NR_ERR
  JMP @nrl_out
nrl_full:
  MOVI r1,4
  ST r1,r10,#NR_ERR
  JMP @nrl_out
nrl_done:
  LD r12,r10,#NR_COUNT
  CMP r12,r0
  JMP[NE] @nrl_out
  MOVI r1,1
  ST r1,r10,#NR_ERR
nrl_out:
  ADD r1,r12,r0
  LD r2,r10,#NR_ERR
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; nrl_getline r1=cur r2=end r3=buf r4=cap -> r1=newcur r2=len
nrl_getline:
  ADD r9,r3,r0
  MOVI r5,0
nrl_gl:
  CMP r1,r2
  JMP[GE] @nrl_gd
  LDB r6,r1,0
  ADDI r1,r1,1
  MOVI r7,10
  CMP r6,r7
  JMP[EQ] @nrl_gd
  CMP r5,r4
  JMP[GE] @nrl_gd
  ADD r7,r9,r5
  ST r6,r7,0
  ADD r5,r5,r13
  JMP @nrl_gl
nrl_gd:
  ADD r2,r5,r0
  RET

; nrl_hex r1=char words r2=len -> r7=value or 0xFFFFFFFF
nrl_hex:
  ST r15,r14,0
  ADD r14,r14,r13
  MOVI r7,0
  MOVI r4,0
  ADD r8,r1,r0
  ADD r9,r2,r0
nrl_h_l:
  CMP r4,r9
  JMP[GE] @nrl_h_d
  ADD r5,r8,r4
  LD r1,r5,0
  CALL @nrl_hexval
  MOVI r2,65535
  SHL r2,r2,16
  MOVI r6,65535
  BOOL.14 r2,r2,r6
  CMP r1,r2
  JMP[EQ] @nrl_h_bad
  SHL r7,r7,4
  BOOL.14 r7,r7,r1
  ADD r4,r4,r13
  JMP @nrl_h_l
nrl_h_d:
  MOVI r2,0
  JMP @nrl_h_ret
nrl_h_bad:
  MOVI r7,65535
  SHL r7,r7,16
  MOVI r2,65535
  BOOL.14 r7,r7,r2
  MOVI r2,1
nrl_h_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; nrl_hexval r1=char -> r1=nibble or 0xFFFFFFFF
nrl_hexval:
  MOVI r2,48
  CMP r1,r2
  JMP[LT] @nrl_hv_a
  MOVI r2,57
  CMP r1,r2
  JMP[GT] @nrl_hv_a
  MOVI r2,48
  SUB r1,r1,r2
  RET
nrl_hv_a:
  MOVI r2,65
  CMP r1,r2
  JMP[LT] @nrl_hv_l
  MOVI r2,70
  CMP r1,r2
  JMP[GT] @nrl_hv_l
  MOVI r2,55
  SUB r1,r1,r2
  RET
nrl_hv_l:
  MOVI r2,97
  CMP r1,r2
  JMP[LT] @nrl_hv_bad
  MOVI r2,102
  CMP r1,r2
  JMP[GT] @nrl_hv_bad
  MOVI r2,87
  SUB r1,r1,r2
  RET
nrl_hv_bad:
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
  RET

; nrl_isneg r1=value -> r1=1 if 0xFFFFFFFF else 0
nrl_isneg:
  MOVI r2,65535
  SHL r2,r2,16
  MOVI r3,65535
  BOOL.14 r2,r2,r3
  CMP r1,r2
  JMP[EQ] @nrl_in_yes
  MOVI r1,0
  RET
nrl_in_yes:
  MOVI r1,1
  RET

; nrl_head_near r1=value -> r1=index or 0xFFFFFFFF
nrl_head_near:
  MOVI r2,0x7FF1
  CMP r1,r2
  JMP[EQ] @nrl_hn0
  MOVI r2,0xFFF1
  CMP r1,r2
  JMP[EQ] @nrl_hn1
  MOVI r2,0x7FF8
  CMP r1,r2
  JMP[EQ] @nrl_hn2
  MOVI r2,0xFFF8
  CMP r1,r2
  JMP[EQ] @nrl_hn3
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
  RET
nrl_hn0:
  MOVI r1,0
  RET
nrl_hn1:
  MOVI r1,1
  RET
nrl_hn2:
  MOVI r1,2
  RET
nrl_hn3:
  MOVI r1,3
  RET

; nrl_head_far r1=value -> r1=index or 0xFFFFFFFF
nrl_head_far:
  MOVI r2,0xF17F
  CMP r1,r2
  JMP[EQ] @nrl_hf0
  MOVI r2,0xF1FF
  CMP r1,r2
  JMP[EQ] @nrl_hf1
  MOVI r2,0xF87F
  CMP r1,r2
  JMP[EQ] @nrl_hf2
  MOVI r2,0xF8FF
  CMP r1,r2
  JMP[EQ] @nrl_hf3
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
  RET
nrl_hf0:
  MOVI r1,0
  RET
nrl_hf1:
  MOVI r1,1
  RET
nrl_hf2:
  MOVI r1,2
  RET
nrl_hf3:
  MOVI r1,3
  RET

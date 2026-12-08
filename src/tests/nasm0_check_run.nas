; nasm0_check_run.nas - native .nan comment checker (nmk CMD=check).
;
; Loads a canonical .nan file at byte 0x400000.  For every code line it
; rebuilds the word from the near/payload/far fields, disassembles it with
; the shared NaN disassembler, and compares the mnemonic/operands with the
; comment text (spaces ignored), skipping str/word/pad data lines exactly
; like nmk.  Prints "check: N mismatches" on COM1.
.org 0
JMP @main
.org 0x1000
.equ SRC    0x400000
.equ TMPW   0x4000
.equ CAPBUF 0x90000
.equ CHK_P    0xF0100
.equ CHK_EXP  0xF0101
.equ CHK_BAD  0xF0102
.equ CHK_LINE 0xF0103
.equ CAP_N    0xF0104
.equ CAP_DONE 0xF0105
.equ CAP_P    0xF0106
.include "../tools/disasm.nas"

main:
  MOVI r13,1
  LA r14,0x600000
  LA r1,#SRC
  ST r1,r0,#CHK_P
  ST r0,r0,#CHK_BAD
  ST r0,r0,#CHK_LINE
chk_line:
  LD r1,r0,#CHK_P
  LDB r2,r1,0
  CMP r2,r0
  JMP[EQ] @chk_done
  MOVI r3,95
  LDB r2,r1,4
  CMP r2,r3
  JMP[NE] @chk_skip
  LDB r2,r1,13
  CMP r2,r3
  JMP[NE] @chk_skip
  ; near value
  CALL @chk_hex4
  ADD r5,r1,r0
  ; payload
  LD r1,r0,#CHK_P
  ADDI r1,r1,5
  CALL @chk_hex8
  ADD r10,r1,r0
  ; far value
  LD r1,r0,#CHK_P
  ADDI r1,r1,14
  CALL @chk_hex4
  ADD r7,r1,r0
  ; find ';'
  LD r1,r0,#CHK_P
  ADDI r1,r1,18
chk_semi:
  LDB r2,r1,0
  CMP r2,r0
  JMP[EQ] @chk_skip
  MOVI r3,10
  CMP r2,r3
  JMP[EQ] @chk_skip
  MOVI r3,59
  CMP r2,r3
  JMP[EQ] @chk_semi_y
  ADDI r1,r1,1
  JMP @chk_semi
chk_semi_y:
  ADDI r1,r1,1
chk_cskip:
  LDB r2,r1,0
  MOVI r3,32
  CMP r2,r3
  JMP[EQ] @chk_cadv
  MOVI r3,9
  CMP r2,r3
  JMP[EQ] @chk_cadv
  JMP @chk_cidx
chk_cadv:
  ADDI r1,r1,1
  JMP @chk_cskip
chk_cidx:
  LDB r2,r1,0
  CMP r2,r0
  JMP[EQ] @chk_skip
  MOVI r3,10
  CMP r2,r3
  JMP[EQ] @chk_skip
  MOVI r3,32
  CMP r2,r3
  JMP[EQ] @chk_idx_d
  MOVI r3,9
  CMP r2,r3
  JMP[EQ] @chk_idx_d
  ADDI r1,r1,1
  JMP @chk_cidx
chk_idx_d:
chk_eskip:
  LDB r2,r1,0
  MOVI r3,32
  CMP r2,r3
  JMP[EQ] @chk_eadv
  MOVI r3,9
  CMP r2,r3
  JMP[EQ] @chk_eadv
  JMP @chk_expect
chk_eadv:
  ADDI r1,r1,1
  JMP @chk_eskip
chk_expect:
  ST r1,r0,#CHK_EXP
  ; skip data comments: str..., word, pad
  LDB r2,r1,0
  MOVI r3,115
  CMP r2,r3
  JMP[NE] @chk_notstr
  LDB r2,r1,1
  MOVI r3,116
  CMP r2,r3
  JMP[NE] @chk_notstr
  LDB r2,r1,2
  MOVI r3,114
  CMP r2,r3
  JMP[EQ] @chk_skip
chk_notstr:
  LDB r2,r1,0
  MOVI r3,119
  CMP r2,r3
  JMP[NE] @chk_notword
  LDB r2,r1,1
  MOVI r3,111
  CMP r2,r3
  JMP[NE] @chk_notword
  LDB r2,r1,2
  MOVI r3,114
  CMP r2,r3
  JMP[NE] @chk_notword
  LDB r2,r1,3
  MOVI r3,100
  CMP r2,r3
  JMP[NE] @chk_notword
  LDB r2,r1,4
  CMP r2,r0
  JMP[EQ] @chk_skip
  MOVI r3,10
  CMP r2,r3
  JMP[EQ] @chk_skip
chk_notword:
  LDB r2,r1,0
  MOVI r3,112
  CMP r2,r3
  JMP[NE] @chk_map
  LDB r2,r1,1
  MOVI r3,97
  CMP r2,r3
  JMP[NE] @chk_map
  LDB r2,r1,2
  MOVI r3,100
  CMP r2,r3
  JMP[NE] @chk_map
  LDB r2,r1,3
  CMP r2,r0
  JMP[EQ] @chk_skip
  MOVI r3,10
  CMP r2,r3
  JMP[EQ] @chk_skip
chk_map:
  ; near index
  ADD r1,r5,r0
  LA r2,@near_tab
  CALL @chk_idx
  LA r3,0xFFFFFFFF
  CMP r1,r3
  JMP[EQ] @chk_skip
  ADD r5,r1,r0
  ; far index
  ADD r1,r7,r0
  LA r2,@far_tab
  CALL @chk_idx
  LA r3,0xFFFFFFFF
  CMP r1,r3
  JMP[EQ] @chk_skip
  ADD r7,r1,r0
  ; build class word
  SHL r3,r5,2
  ADD r3,r3,r7
  ADD r1,r10,r0
  LA r2,#TMPW
  STW r1,r2,r3
  ; capture disassembly
  ST r0,r0,#CAP_N
  ST r0,r0,#CAP_DONE
  LA r1,#CAPBUF
  ST r1,r0,#CAP_P
  LA r1,#TMPW
  CALL @dis_word
  LD r1,r0,#CAP_DONE
  CMP r1,r0
  JMP[EQ] @chk_skip
  LD r1,r0,#CHK_EXP
  LA r2,#CAPBUF
  CALL @chk_cmp
  CMP r1,r0
  JMP[NE] @chk_skip
  LA r1,@s_mis
  SHL r1,r1,2
  CALL @chk_puts
  LD r1,r0,#CHK_LINE
  CALL @chk_dec
  LA r1,@s_colon
  SHL r1,r1,2
  CALL @chk_puts
  LA r1,#CAPBUF
  CALL @chk_puts
  LA r1,@s_arrow
  SHL r1,r1,2
  CALL @chk_puts
  LD r1,r0,#CHK_EXP
  CALL @chk_puts
  MOVI r1,10
  PUTC r1
  LD r1,r0,#CHK_BAD
  ADDI r1,r1,1
  ST r1,r0,#CHK_BAD
chk_skip:
  LD r1,r0,#CHK_P
chk_skip_l:
  LDB r2,r1,0
  CMP r2,r0
  JMP[EQ] @chk_endline
  MOVI r3,10
  CMP r2,r3
  JMP[EQ] @chk_nl
  ADDI r1,r1,1
  JMP @chk_skip_l
chk_nl:
  ADDI r1,r1,1
chk_endline:
  ST r1,r0,#CHK_P
  LD r2,r0,#CHK_LINE
  ADDI r2,r2,1
  ST r2,r0,#CHK_LINE
  JMP @chk_line
chk_done:
  LA r1,@s_check
  SHL r1,r1,2
  CALL @chk_puts
  LD r1,r0,#CHK_BAD
  CALL @chk_dec
  LA r1,@s_mm
  SHL r1,r1,2
  CALL @chk_puts
  MOVI r1,10
  PUTC r1
  HALT

; ---- helpers -------------------------------------------------------------
; chk_hex4: r1=byte ptr -> r1=value (4 uppercase/lowercase hex digits)
chk_hex4:
  MOVI r6,4
  JMP @chk_hexn
; chk_hex8: r1=byte ptr -> r1=value
chk_hex8:
  MOVI r6,8
chk_hexn:
  ST r15,r14,0
  ADD r14,r14,r13
  MOVI r2,0
chk_hx_l:
  LDB r3,r1,0
  CALL @chk_hv
  SHL r2,r2,4
  ADD r2,r2,r3
  ADDI r1,r1,1
  SUB r6,r6,r13
  CMP r6,r0
  JMP[NE] @chk_hx_l
  ADD r1,r2,r0
  SUB r14,r14,r13
  LD r15,r14,0
  RET
chk_hv:
  MOVI r4,48
  CMP r3,r4
  JMP[LT] @chk_hv_a
  MOVI r4,57
  CMP r3,r4
  JMP[GT] @chk_hv_a
  MOVI r4,48
  SUB r3,r3,r4
  RET
chk_hv_a:
  MOVI r4,65
  CMP r3,r4
  JMP[LT] @chk_hv_l
  MOVI r4,70
  CMP r3,r4
  JMP[GT] @chk_hv_l
  MOVI r4,55
  SUB r3,r3,r4
  RET
chk_hv_l:
  MOVI r4,55
  SUB r3,r3,r4
  RET

; chk_idx: r1=value r2=table -> r1=index or -1
chk_idx:
  MOVI r3,0
chk_ix_l:
  MOVI r4,4
  CMP r3,r4
  JMP[GE] @chk_ix_no
  ADD r4,r2,r3
  LD r4,r4,0
  CMP r4,r1
  JMP[EQ] @chk_ix_y
  ADDI r3,r3,1
  JMP @chk_ix_l
chk_ix_y:
  ADD r1,r3,r0
  RET
chk_ix_no:
  LA r1,0xFFFFFFFF
  RET

; chk_cmp: r1=expected byte ptr r2=captured byte ptr -> r1=1 equal / 0 diff
chk_cmp:
chk_cm_l:
  ; skip spaces in expected
  LDB r3,r1,0
  MOVI r4,32
  CMP r3,r4
  JMP[EQ] @chk_cm_e
  MOVI r4,9
  CMP r3,r4
  JMP[EQ] @chk_cm_e
  JMP @chk_cm_eend
chk_cm_e:
  ADDI r1,r1,1
  JMP @chk_cm_l
chk_cm_eend:
  ; skip spaces in captured
chk_cm_c:
  LDB r4,r2,0
  MOVI r5,32
  CMP r4,r5
  JMP[EQ] @chk_cm_ca
  MOVI r5,9
  CMP r4,r5
  JMP[EQ] @chk_cm_ca
  JMP @chk_cm_cend
chk_cm_ca:
  ADDI r2,r2,1
  JMP @chk_cm_c
chk_cm_cend:
  ; expected end?
  CMP r3,r0
  JMP[EQ] @chk_cm_ee
  MOVI r5,10
  CMP r3,r5
  JMP[EQ] @chk_cm_ee
  ; captured end?
  CMP r4,r0
  JMP[EQ] @chk_cm_no
  CMP r3,r4
  JMP[NE] @chk_cm_no
  ADDI r1,r1,1
  ADDI r2,r2,1
  JMP @chk_cm_l
chk_cm_ee:
  CMP r4,r0
  JMP[EQ] @chk_cm_yes
  MOVI r5,10
  CMP r4,r5
  JMP[EQ] @chk_cm_yes
  JMP @chk_cm_no
chk_cm_yes:
  MOVI r1,1
  RET
chk_cm_no:
  MOVI r1,0
  RET

; chk_puts: r1=byte ptr -> COM1
chk_puts:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r14,0
chk_ps_l:
  LD r1,r14,0
  LDB r2,r1,0
  CMP r2,r0
  JMP[EQ] @chk_ps_d
  MOVI r3,10
  CMP r2,r3
  JMP[EQ] @chk_ps_d
  PUTC r2
  ADDI r1,r1,1
  ST r1,r14,0
  JMP @chk_ps_l
chk_ps_d:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; chk_dec: r1=unsigned -> decimal COM1
chk_dec:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r14,0
  LA r6,0x1040F
  MOVI r7,0
chk_dc_l:
  LD r3,r14,0
  CMP r3,r0
  JMP[NE] @chk_dc_d
  CMP r7,r0
  JMP[NE] @chk_dc_out
  MOVI r1,48
  PUTC r1
  JMP @chk_dc_ret
chk_dc_d:
  MOVI r4,10
  DIVU r5,r3,r4
  MODU r2,r3,r4
  MOVI r4,48
  ADD r2,r2,r4
  STB r2,r6,0
  ADDI r6,r6,-1
  ADDI r7,r7,1
  ST r5,r14,0
  JMP @chk_dc_l
chk_dc_out:
  ADDI r6,r6,1
chk_dc_ol:
  LDB r1,r6,0
  PUTC r1
  ADDI r6,r6,1
  SUB r7,r7,r13
  CMP r7,r0
  JMP[NE] @chk_dc_ol
chk_dc_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; disassembler output hook
dis_out:
  ST r1,r14,0
  ST r2,r14,1
  MOVI r1,10
  CMP r9,r1
  JMP[EQ] @do_nl
  LD r1,r0,#CAP_N
  MOVI r2,24
  CMP r1,r2
  JMP[LT] @do_inc
  LD r2,r0,#CAP_P
  STB r9,r2,0
  ADDI r2,r2,1
  ST r2,r0,#CAP_P
do_inc:
  ADDI r1,r1,1
  ST r1,r0,#CAP_N
  JMP @do_ret
do_nl:
  LD r2,r0,#CAP_P
  STB r0,r2,0
  MOVI r1,1
  ST r1,r0,#CAP_DONE
do_ret:
  LD r1,r14,0
  LD r2,r14,1
  RET

s_check:
.str "check: "
s_mis:
.str "MISMATCH "
s_colon:
.str ": "
s_arrow:
.str " <> "
s_mm:
.str " mismatches"
near_tab:
.word 0x7FF1,0xFFF1,0x7FF8,0xFFF8
far_tab:
.word 0xF17F,0xF1FF,0xF87F,0xF8FF
chk_p:
.word 0
chk_exp:
.word 0
chk_bad:
.word 0
chk_lineno:
.word 0
cap_n:
.word 0
cap_done:
.word 0
cap_p:
.word 0

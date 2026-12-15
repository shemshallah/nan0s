; nasm0_text_run.nas - assemble source bytes and emit canonical .nan text.
;
; Source at byte 0x400000, packed 4-chars/word at word 0x600000, output at
; word 0x200000.  The emitted .nan text is written at byte 0x3000000 and its
; byte length is stored at word 0x40E1 for a --peek/count pass.
.org 0
JMP @main
.org 0x1000
.include "../prog/nasm.nas"

.equ NTR_OPTR 0x40E0
.equ NTR_LEN  0x40E1
.equ NTR_LLEN 0x40E2
.equ NTR_LPTR 0x40E3
.equ NTR_DECV 0x40E4
.equ NTR_LVAL 0x40E5
.equ NTR_TCUR 0x40E6
.equ NTR_LSTART 0x40E7

main:
  MOVI r13,1
  LA r14,0x500000

  LA r1,0x400000
  LA r2,0x1800000
ntr_pack:
  LDB r3,r1,0
  STB r3,r2,0
  ADDI r1,r1,1
  ADDI r2,r2,1
  CMP r3,r0
  JMP[NE] @ntr_pack

  LA r1,0x600000
  ST r1,r0,#V_SRCB
  LA r1,0x200000
  ST r1,r0,#V_OUTB
  LA r1,0x400000
  ST r1,r0,#V_LABB
  ST r0,r0,#V_EXPB
  ST r0,r0,#V_EXPCB
  ST r0,r0,#V_ERR
  ST r0,r0,#V_MIRR
  ST r0,r0,#V_NLAB
  MOVI r1,1
  ST r1,r0,#V_PASS
  CALL @run
  MOVI r1,2
  ST r1,r0,#V_PASS
  CALL @run
  LD r1,r0,#V_ERR
  CMP r1,r0
  JMP[NE] @ntr_fail

  LA r1,0x3000000
  ST r1,r0,#NTR_OPTR
  MOVI r11,0
ntr_l:
  LD r5,r0,#V_IDX
  CMP r11,r5
  JMP[GE] @ntr_done
  LA r6,0x200000
  ADD r6,r6,r11
  LD r9,r6,0
  LDN r10,r6,0

  ; near[n>>2]
  SHR r5,r10,2
  SHL r5,r5,2
  LA r6,@ntr_near_text
  ADD r6,r6,r5
  MOVI r7,4
ntr_near_l:
  LD r1,r6,0
  CALL @ntr_putc
  ADDI r6,r6,1
  SUB r7,r7,r13
  CMP r7,r0
  JMP[NE] @ntr_near_l
  MOVI r1,95
  CALL @ntr_putc
  ; payload
  ADD r1,r9,r0
  CALL @ntr_hex8
  MOVI r1,95
  CALL @ntr_putc
  ; far[n&3]
  MOVI r1,3
  BOOL.8 r5,r10,r1
  SHL r5,r5,2
  LA r6,@ntr_far_text
  ADD r6,r6,r5
  MOVI r7,4
ntr_far_l:
  LD r1,r6,0
  CALL @ntr_putc
  ADDI r6,r6,1
  SUB r7,r7,r13
  CMP r7,r0
  JMP[NE] @ntr_far_l
  MOVI r1,10
  CALL @ntr_putc
  ADDI r11,r11,1
  JMP @ntr_l

ntr_done:
  LD r1,r0,#NTR_OPTR
  LA r2,0x3000000
  SUB r1,r1,r2
  ST r1,r0,#NTR_LEN
  LD r1,r0,#NTR_OPTR
  ST r1,r0,#NTR_LPTR
  ST r1,r0,#NTR_LSTART

  ; ---- labels: emit "name value" for every whole-line label definition.
  ; Scan source lines forward into a line-start array, then walk lines
  ; backward and pair each label with its (append-ordered) table entry from
  ; the end.  A small open-addressed hash set keeps only the last definition
  ; of a duplicated name, matching nmk's last-wins label table.
  LD r1,r0,#V_NLAB
  CMP r1,r0
  JMP[EQ] @ntr_lab_no
  LA r11,0x400000
  LA r10,0x900000
  MOVI r9,0
ntr_lines:
  ST r11,r10,0
  ADDI r10,r10,1
  ADDI r9,r9,1
ntr_lskip:
  LDB r1,r11,0
  CMP r1,r0
  JMP[EQ] @ntr_lines_done
  MOVI r2,10
  CMP r1,r2
  JMP[EQ] @ntr_lnext
  ADDI r11,r11,1
  JMP @ntr_lskip
ntr_lnext:
  ADDI r11,r11,1
  JMP @ntr_lines
ntr_lines_done:
  LD r1,r0,#V_NLAB
  SUB r1,r1,r13
  ST r1,r0,#NTR_TCUR

  ; zero the 16384-slot hash set (2 words each) at word 0x800000
  LA r2,0x800000
  MOVI r3,32768
ntr_hs_zero:
  ST r0,r2,0
  ST r0,r2,1
  ADDI r2,r2,2
  SUB r3,r3,r13
  CMP r3,r0
  JMP[NE] @ntr_hs_zero

ntr_line_loop:
  CMP r9,r0
  JMP[EQ] @ntr_lab_no
  SUB r9,r9,r13
  LA r10,0x900000
  ADD r10,r10,r9
  LD r11,r10,0
ntr_pl_ws:
  LDB r1,r11,0
  MOVI r2,32
  CMP r1,r2
  JMP[EQ] @ntr_pl_adv
  MOVI r2,9
  CMP r1,r2
  JMP[EQ] @ntr_pl_adv
  MOVI r2,13
  CMP r1,r2
  JMP[EQ] @ntr_pl_adv
  JMP @ntr_pl_chk
ntr_pl_adv:
  ADDI r11,r11,1
  JMP @ntr_pl_ws
ntr_pl_chk:
  MOVI r2,59
  CMP r1,r2
  JMP[EQ] @ntr_line_loop
  CALL @isid
  CMP r6,r0
  JMP[EQ] @ntr_line_loop
  ADD r12,r11,r0
  MOVI r5,5381
  LA r2,0x9E3779B9
  ST r2,r0,#V_H2
ntr_pl_name:
  LDB r1,r11,0
  CALL @isid
  CMP r6,r0
  JMP[EQ] @ntr_pl_nend
  SHL r6,r5,5
  ADD r5,r6,r5
  ADD r5,r5,r1
  LD r2,r0,#V_H2
  SHL r3,r2,7
  ADD r2,r2,r3
  ADD r2,r2,r1
  ST r2,r0,#V_H2
  ADDI r11,r11,1
  JMP @ntr_pl_name
ntr_pl_nend:
  MOVI r2,58
  CMP r1,r2
  JMP[NE] @ntr_line_loop
  ADD r10,r11,r0
  ADDI r11,r11,1
ntr_pl_rest:
  LDB r1,r11,0
  CMP r1,r0
  JMP[EQ] @ntr_pl_look
  MOVI r2,10
  CMP r1,r2
  JMP[EQ] @ntr_pl_look
  MOVI r2,32
  CMP r1,r2
  JMP[EQ] @ntr_pl_rnext
  MOVI r2,9
  CMP r1,r2
  JMP[EQ] @ntr_pl_rnext
  MOVI r2,13
  CMP r1,r2
  JMP[EQ] @ntr_pl_rnext
  MOVI r2,59
  CMP r1,r2
  JMP[EQ] @ntr_pl_look
  JMP @ntr_line_loop
ntr_pl_rnext:
  ADDI r11,r11,1
  JMP @ntr_pl_rest

ntr_pl_look:
  ; dedup hash set: slot = h1 & 0x3FFF
  MOVI r2,32767
  BOOL.8 r4,r5,r2
ntr_hs_probe:
  LA r6,0x800000
  ADD r6,r6,r4
  ADD r6,r6,r4
  LD r2,r6,0
  CMP r2,r0
  JMP[EQ] @ntr_hs_new
  CMP r2,r5
  JMP[NE] @ntr_hs_next
  LD r3,r6,1
  LD r2,r0,#V_H2
  CMP r3,r2
  JMP[EQ] @ntr_line_loop
ntr_hs_next:
  ADDI r4,r4,1
  MOVI r2,32767
  BOOL.8 r4,r4,r2
  JMP @ntr_hs_probe
ntr_hs_new:
  ST r5,r6,0
  LD r2,r0,#V_H2
  ST r2,r6,1

  ; pair with the newest unused table entry at or below NTR_TCUR
  LD r3,r0,#NTR_TCUR
ntr_tp_l:
  LA r6,0x400000
  MOVI r2,3
  MUL r7,r3,r2
  ADD r6,r6,r7
  LD r2,r6,0
  CMP r2,r5
  JMP[NE] @ntr_tp_n
  LD r7,r6,1
  LD r2,r0,#V_H2
  CMP r7,r2
  JMP[EQ] @ntr_tp_hit
ntr_tp_n:
  ADDI r2,r3,1
  CMP r2,r0
  JMP[EQ] @ntr_line_loop
  SUB r3,r3,r13
  ST r3,r0,#NTR_TCUR
  JMP @ntr_tp_l
ntr_tp_hit:
  ST r3,r0,#NTR_TCUR
  LD r8,r6,2
ntr_em_n:
  CMP r12,r10
  JMP[GE] @ntr_em_val
  LDB r1,r12,0
  CALL @ntr_putc_l
  ADDI r12,r12,1
  JMP @ntr_em_n
ntr_em_val:
  MOVI r1,32
  CALL @ntr_putc_l
  ST r8,r0,#NTR_LVAL
  LD r1,r0,#NTR_LVAL
  CALL @ntr_dec
  MOVI r1,10
  CALL @ntr_putc_l
  JMP @ntr_line_loop

ntr_lab_no:
ntr_lab_end:
  LD r1,r0,#NTR_LPTR
  LD r2,r0,#NTR_LSTART
  SUB r1,r1,r2
  ST r1,r0,#NTR_LLEN

  MOVI r1,80
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

ntr_fail:
  MOVI r1,70
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

ntr_putc:
  LD r2,r0,#NTR_OPTR
  STB r1,r2,0
  ADDI r2,r2,1
  ST r2,r0,#NTR_OPTR
  RET

; ntr_hex4 / ntr_hex8: r1=value -> uppercase hex text
ntr_hex4:
  MOVI r2,4
  JMP @ntr_hexn
ntr_hex8:
  MOVI r2,8
ntr_hexn:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r14,0
  ST r2,r14,1
ntr_hx_l:
  LD r1,r14,0
  SHR r3,r1,28
  MOVI r4,48
  ADD r4,r4,r3
  MOVI r5,10
  MOVI r7,7
  CMP r3,r5
  JMP[LT] @ntr_hx_n
  ADD r4,r4,r7
ntr_hx_n:
  ADD r1,r4,r0
  CALL @ntr_putc
  LD r1,r14,0
  SHL r1,r1,4
  ST r1,r14,0
  LD r2,r14,1
  SUB r2,r2,r13
  ST r2,r14,1
  CMP r2,r0
  JMP[NE] @ntr_hx_l
  SUB r14,r14,r13
  LD r15,r14,0
  RET

ntr_putc_l:
  LD r2,r0,#NTR_LPTR
  STB r1,r2,0
  ADDI r2,r2,1
  ST r2,r0,#NTR_LPTR
  RET

; ntr_dec: r1 = unsigned value -> decimal text
ntr_dec:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r14,0
  LA r7,0x1040F
  MOVI r10,0
ntr_dec_l:
  LD r3,r14,0
  CMP r3,r0
  JMP[NE] @ntr_dec_d
  CMP r10,r0
  JMP[NE] @ntr_dec_out
  MOVI r1,48
  CALL @ntr_putc_l
  JMP @ntr_dec_ret
ntr_dec_d:
  MOVI r4,10
  DIVU r5,r3,r4
  MODU r6,r3,r4
  MOVI r8,48
  ADD r6,r6,r8
  STB r6,r7,0
  ADDI r7,r7,-1
  ADDI r10,r10,1
  ST r5,r14,0
  JMP @ntr_dec_l
ntr_dec_out:
  ADDI r7,r7,1
  LDB r1,r7,0
  CALL @ntr_putc_l
  SUB r10,r10,r13
  CMP r10,r0
  JMP[NE] @ntr_dec_out
ntr_dec_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

ntr_near_text:
 .word 55,70,70,49, 70,70,70,49, 55,70,70,56, 70,70,70,56
ntr_far_text:
 .word 70,49,55,70, 70,49,70,70, 70,56,55,70, 70,56,70,70

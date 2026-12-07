; mkcart.nas - mkimg cartridge store/title/TOC helpers (simplified carts).
;
; Simplified catalog line: SLOT:FILE:TITLE (year/hall/badge are zero).
; Store and TOC layout are unchanged:
;   TOC 22000 + 16*k, titles 23600 + 16*k, store from 25000.

; mkcart_store r1=w0 r2=w1 r3=pay classes r4=pay payloads r5=count r6=dst
;   -> r1=CH r2=CH2 r3=CC
mkcart_store:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ADD r10,r3,r0
  ADD r11,r4,r0
  ADD r12,r6,r0
  MOVI r7,0
mcs_l:
  CMP r7,r5
  JMP[GE] @mcs_seal
  ADD r8,r10,r7
  LD r8,r8,0
  ADD r9,r12,r7
  ADD r9,r1,r9
  ST r8,r9,0
  ADD r8,r11,r7
  LD r8,r8,0
  ADD r9,r12,r7
  ADD r9,r2,r9
  ST r8,r9,0
  ADD r7,r7,r13
  JMP @mcs_l
mcs_seal:
  ADD r1,r10,r0
  ADD r2,r11,r0
  ADD r3,r5,r0
  CALL @mk_seal
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; mkcart_title r1=w1 r2=title chars r3=len r4=word addr
;   Packs 4 chars/word LE; caller has zeroed the 16-word slot.
mkcart_title:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ADD r10,r2,r0
  ADD r11,r4,r0
  ADD r12,r1,r0
  MOVI r6,0
mct_l:
  CMP r6,r3
  JMP[GE] @mct_done
  ADD r7,r10,r6
  LD r7,r7,0
  MOVI r8,4
  DIVU r4,r6,r8
  MODU r5,r6,r8
  ; shift by 8*j
  CMP r5,r0
  JMP[NE] @mct_1
  JMP @mct_sh
mct_1:
  MOVI r8,1
  CMP r5,r8
  JMP[NE] @mct_2
  SHL r7,r7,8
  JMP @mct_sh
mct_2:
  MOVI r8,2
  CMP r5,r8
  JMP[NE] @mct_3
  SHL r7,r7,16
  JMP @mct_sh
mct_3:
  SHL r7,r7,24
mct_sh:
  ADD r8,r4,r11
  ADD r8,r12,r8
  LD r9,r8,0
  BOOL.14 r9,r9,r7
  ST r9,r8,0
  ADD r6,r6,r13
  JMP @mct_l
mct_done:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; mkcart_toc r1=w1 r2=index r3=record: slot,title,store,pay,CH,CH2,CC
mkcart_toc:
  MOVI r4,16
  MUL r4,r2,r4
  MOVI r5,22000
  ADD r4,r4,r5
  ADD r4,r1,r4
  LD r5,r3,0
  ST r5,r4,0
  LD r5,r3,1
  ST r5,r4,3
  LD r5,r3,2
  ST r5,r4,4
  LD r5,r3,3
  ST r5,r4,5
  ST r0,r4,7
  LD r5,r3,4
  ST r5,r4,8
  LD r5,r3,5
  ST r5,r4,10
  LD r5,r3,6
  ST r5,r4,11
  RET

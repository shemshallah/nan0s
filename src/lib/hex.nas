; hex.nas - NaN-native hex text <-> byte codec (one byte per word).
;
; hex_parse r1=text r2=len r3=dst -> r1=byte count, or -1 on a bad digit/odd count
; hex_emit  r1=bytes r2=len r3=dst -> r1=text length (2*len)
; Whitespace (space/tab/CR/LF) is ignored on input.
hexval:
  MOVI r2,48
  CMP r1,r2
  JMP[LT] @hv_a
  MOVI r2,57
  CMP r1,r2
  JMP[GT] @hv_a
  MOVI r2,48
  SUB r1,r1,r2
  RET
hv_a:
  MOVI r2,65
  CMP r1,r2
  JMP[LT] @hv_l
  MOVI r2,70
  CMP r1,r2
  JMP[GT] @hv_l
  MOVI r2,55
  SUB r1,r1,r2
  RET
hv_l:
  MOVI r2,97
  CMP r1,r2
  JMP[LT] @hv_bad
  MOVI r2,102
  CMP r1,r2
  JMP[GT] @hv_bad
  MOVI r2,87
  SUB r1,r1,r2
  RET
hv_bad:
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
  RET

hex_parse:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ADD r10,r1,r0
  ADD r11,r2,r0
  ADD r12,r3,r0
  MOVI r9,0            ; output count
  MOVI r8,0            ; pending high flag
  MOVI r7,0            ; pending nibble
  MOVI r6,0            ; input index
hp_l:
  CMP r6,r11
  JMP[GE] @hp_done
  ADD r1,r10,r6
  LD r1,r1,0
  ADD r6,r6,r13
  MOVI r2,32
  CMP r1,r2
  JMP[EQ] @hp_l
  MOVI r2,9
  CMP r1,r2
  JMP[EQ] @hp_l
  MOVI r2,13
  CMP r1,r2
  JMP[EQ] @hp_l
  MOVI r2,10
  CMP r1,r2
  JMP[EQ] @hp_l
  CALL @hexval
  MOVI r2,65535
  SHL r2,r2,16
  MOVI r3,65535
  BOOL.14 r2,r2,r3
  CMP r1,r2
  JMP[EQ] @hp_bad
  CMP r8,r0
  JMP[NE] @hp_lo
  ADD r7,r1,r0
  MOVI r8,1
  JMP @hp_l
hp_lo:
  SHL r7,r7,4
  BOOL.14 r7,r7,r1
  ADD r1,r12,r9
  ST r7,r1,0
  ADD r9,r9,r13
  MOVI r8,0
  JMP @hp_l
hp_done:
  CMP r8,r0
  JMP[NE] @hp_bad
  ADD r1,r9,r0
  JMP @hp_ret
hp_bad:
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
hp_ret:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

hex_emit:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ADD r10,r1,r0
  ADD r11,r2,r0
  ADD r12,r3,r0
  MOVI r9,0
he_l:
  CMP r9,r11
  JMP[GE] @he_done
  ADD r1,r10,r9
  LD r1,r1,0
  MOVI r4,0
  SHR r2,r1,4
  CALL @hexd
  MOVI r3,15
  BOOL.8 r2,r1,r3
  CALL @hexd
  ADD r9,r9,r13
  JMP @he_l
he_done:
  MOVI r1,2
  MUL r1,r11,r1
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET
hexd:
  MOVI r3,10
  CMP r2,r3
  JMP[LT] @hd_n
  ADDI r2,r2,39
hd_n:
  ADDI r2,r2,48
  ; dst = r12 + 2*count + (second?1:0): use r9 and a flag in r4
  MOVI r3,2
  MUL r3,r9,r3
  ADD r3,r12,r3
  ADD r3,r3,r4
  ST r2,r3,0
  MOVI r4,1
  RET

; a64_ops_test.nas - A64 core parity for the ops the x86_64 gold core has:
; NOP, DP4B (exact signed-i8 dot product, k=(Z,0)), OUTSW (r[d] words from
; guest address b to port a, no register writeback).
; Prints 'P' and halts on success, or the failing check's digit.
.org 0
JMP @main
.org 0x1000
main:
  MOVI r13,1
  LA r14,0x80000

  ; NOP must be a no-op.
  MOVI r12,49
  NOP

  ; DP4B: (1,2,3,4).(5,6,7,8) = 5+12+21+32 = 70
  MOVI r12,50
  MOVI r1,0x0201
  MOVHI r1,0x0403
  MOVI r2,0x0605
  MOVHI r2,0x0807
  DP4B r3,r1,r2
  MOVI r4,70
  CMP r3,r4
  JMP[NE] @fail

  ; DP4B: (-1,-2,-3,-4).(1,2,3,4) = -30
  MOVI r12,51
  MOVI r1,0xFEFF
  MOVHI r1,0xFCFD
  MOVI r2,0x0201
  MOVHI r2,0x0403
  DP4B r3,r1,r2
  MOVI r4,0xFFE2
  MOVHI r4,0xFFFF
  CMP r3,r4
  JMP[NE] @fail

  ; DP4B zero result sets Z.
  MOVI r12,52
  MOVI r6,0
  DP4B r3,r0,r0
  MOVI[EQ] r6,1
  CMP r6,r0
  JMP[EQ] @fail

  ; OUTSW r7,r8,r9: two words from 0x2000 to port 0x4E06, no writeback.
  MOVI r12,53
  LA r5,0x2000
  MOVI r6,0xAAAA
  ST r6,r5,0
  MOVI r6,0xBBBB
  ST r6,r5,1
  MOVI r7,2
  MOVI r8,0x4E06
  MOVI r9,0x2000
  OUTSW r7,r8,r9
  INL r10,r8
  MOVI r11,0xBBBB
  CMP r10,r11
  JMP[NE] @fail

  MOVI r12,54
  MOVI r11,2
  CMP r7,r11
  JMP[NE] @fail

  ; DISPSET VBE descriptor 1024x768 -> geometry over the RAM framebuffer.
  MOVI r12,55
  MOVI r1,0x0300
  MOVHI r1,0x0400
  DISPSET r1
  FBINFO r2
  MOVI r4,0x0300
  MOVHI r4,0x0400
  CMP r2,r4
  JMP[NE] @fail

  ; VPOKE/VPEEK in graphics mode.
  MOVI r12,56
  MOVI r2,0x5A
  MOVI r1,0x100
  VPOKE r2,r1
  VPEEK r3,r1
  CMP r3,r2
  JMP[NE] @fail

  ; FBFILL 4 bytes at 0x200 with 0x77, then FBCOPY them to 0x300.
  MOVI r12,57
  MOVI r5,4
  MOVI r6,0x200
  MOVI r7,0x77
  FBFILL r5,r6,r7
  MOVI r1,0x200
  VPEEK r3,r1
  CMP r3,r7
  JMP[NE] @fail
  MOVI r5,4
  MOVI r6,0x300
  MOVI r7,0x200
  FBCOPY r5,r6,r7
  MOVI r1,0x300
  VPEEK r3,r1
  MOVI r4,0x77
  CMP r3,r4
  JMP[NE] @fail

  MOVI r1,80
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
fail:
  ADD r1,r12,r0
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

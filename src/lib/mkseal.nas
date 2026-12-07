; mkseal.nas - mkimg cartridge seals (FNV-1a A/B + class chain).
;
; mk_seal r1=class words r2=payload words r3=count
;         -> r1=seal A r2=seal B r3=class chain
; Mirrors mkimg.awk storecart():
;   h  = FNV1a(h, payload)
;   h2 = FNV1a(h2, bswap32(payload))
;   cc = rotl4(cc) ^ class
.equ MK_BS 0xF0F00
mk_seal:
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
  MOVI r4,0x9DC5
  MOVHI r4,0x811C
  ADD r5,r4,r0
  MOVI r6,0
  MOVI r7,0
ms_l:
  CMP r7,r12
  JMP[GE] @ms_done
  ADD r8,r11,r7
  LD r8,r8,0
  BOOL.6 r9,r4,r8
  MOVI r1,0x0193
  MOVHI r1,0x0100
  MUL r4,r9,r1
  ; bswap payload
  ST r8,r0,#MK_BS
  LA r2,#MK_BS
  BSWAPM r2,0
  LD r9,r2,0
  BOOL.6 r9,r5,r9
  MUL r5,r9,r1
  ; rotl4 class chain
  SHL r8,r6,4
  SHR r9,r6,28
  BOOL.14 r6,r8,r9
  ADD r8,r10,r7
  LD r8,r8,0
  BOOL.6 r6,r6,r8
  ADD r7,r7,r13
  JMP @ms_l
ms_done:
  ADD r1,r4,r0
  ADD r2,r5,r0
  ADD r3,r6,r0
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

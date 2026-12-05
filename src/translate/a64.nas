; a64.nas - AArch64 backend slice. Fixed 32-bit little-endian instructions.
a64_emit_nop:
  MOVI r1,0x201F
  MOVHI r1,0xD503
  JMP @common_emit32
a64_emit_ret:
  MOVI r1,0x03C0
  MOVHI r1,0xD65F
  JMP @common_emit32
; r3 = register number 0..30
a64_emit_br:
  MOVI r1,0x0000
  MOVHI r1,0xD61F
  MOVI r4,5
  MUL r3,r3,r4
  BOOL.14 r1,r1,r3
  JMP @common_emit32
; r1 = imm16, r3 = Rd, r4 = shift (0,16,32,48)
a64_emit_movz:
  ST r15,r0,@am_ret
  ST r1,r0,@am_imm
  ST r3,r0,@am_rd
  ST r4,r0,@am_sh
  MOVI r1,0x0000
  MOVHI r1,0xD280
  LD r5,r0,@am_imm
  SHL r5,r5,5
  BOOL.14 r1,r1,r5
  LD r5,r0,@am_sh
  SHR r5,r5,4
  SHL r5,r5,21
  BOOL.14 r1,r1,r5
  LD r5,r0,@am_rd
  BOOL.14 r1,r1,r5
  CALL @common_emit32
  LD r15,r0,@am_ret
  RET
am_ret:
.word 0
am_imm:
.word 0
am_rd:
.word 0
am_sh:
.word 0
; r3 = Rd, r4 = Rn, r5 = Rm
a64_emit_add:
  ST r15,r0,@aa_ret
  MOVI r1,0x0000
  MOVHI r1,0x8B00
  SHL r6,r5,16
  BOOL.14 r1,r1,r6
  SHL r6,r4,5
  BOOL.14 r1,r1,r6
  BOOL.14 r1,r1,r3
  CALL @common_emit32
  LD r15,r0,@aa_ret
  RET
aa_ret:
.word 0
; r1 = imm16
a64_emit_svc:
  ST r15,r0,@as_ret
  MOVI r6,0x0001
  MOVHI r6,0xD400
  SHL r1,r1,5
  BOOL.14 r6,r6,r1
  ADD r1,r6,r0
  CALL @common_emit32
  LD r15,r0,@as_ret
  RET
as_ret:
.word 0

; r3 = Rt (0..30), r4 = byte offset from x21 (multiple of 4), r2 = out
a64_emit_str_w21:
  ST r15,r0,@asw_ret
  MOVI r1,0xB900
  SHL r1,r1,16
  SHR r5,r4,2
  SHL r5,r5,10
  BOOL.14 r1,r1,r5
  MOVI r5,21
  SHL r5,r5,5
  BOOL.14 r1,r1,r5
  BOOL.14 r1,r1,r3
  CALL @common_emit32
  LD r15,r0,@asw_ret
  RET
asw_ret:
.word 0

; ---- NEON encoders: r3/r4/r5 arguments, r2=out byte ptr ----
; ldr qRt,[xRn,#imm] (imm multiple of 16)
a64_emit_ldr_q:
  ST r15,r0,@alq_ret
  LA r1,0x3DC00000
  SHR r6,r5,4
  SHL r6,r6,10
  BOOL.14 r1,r1,r6
  SHL r6,r4,5
  BOOL.14 r1,r1,r6
  BOOL.14 r1,r1,r3
  CALL @common_emit32
  LD r15,r0,@alq_ret
  RET
alq_ret:
.word 0
; str qRt,[xRn,#imm]
a64_emit_str_q:
  ST r15,r0,@asq_ret
  LA r1,0x3D800000
  SHR r6,r5,4
  SHL r6,r6,10
  BOOL.14 r1,r1,r6
  SHL r6,r4,5
  BOOL.14 r1,r1,r6
  BOOL.14 r1,r1,r3
  CALL @common_emit32
  LD r15,r0,@asq_ret
  RET
asq_ret:
.word 0
; sdot vD.4s,vA.16b,vB.16b
a64_emit_sdot:
  ST r15,r0,@asd_ret
  LA r1,0x4E809400
  SHL r6,r5,16
  BOOL.14 r1,r1,r6
  SHL r6,r4,5
  BOOL.14 r1,r1,r6
  BOOL.14 r1,r1,r3
  CALL @common_emit32
  LD r15,r0,@asd_ret
  RET
asd_ret:
.word 0
; addv sD,vA.4s
a64_emit_addv:
  ST r15,r0,@aav_ret
  LA r1,0x4EB1B800
  SHL r6,r4,5
  BOOL.14 r1,r1,r6
  BOOL.14 r1,r1,r3
  CALL @common_emit32
  LD r15,r0,@aav_ret
  RET
aav_ret:
.word 0
; scvtf vD.4s,vA.4s
a64_emit_scvtf4:
  ST r15,r0,@asc_ret
  LA r1,0x4E21D800
  SHL r6,r4,5
  BOOL.14 r1,r1,r6
  BOOL.14 r1,r1,r3
  CALL @common_emit32
  LD r15,r0,@asc_ret
  RET
asc_ret:
.word 0
; fmul vD.4s,vA.4s,vB.4s
a64_emit_fmul4:
  ST r15,r0,@afm_ret
  LA r1,0x6E20DC00
  SHL r6,r5,16
  BOOL.14 r1,r1,r6
  SHL r6,r4,5
  BOOL.14 r1,r1,r6
  BOOL.14 r1,r1,r3
  CALL @common_emit32
  LD r15,r0,@afm_ret
  RET
afm_ret:
.word 0
; fadd vD.4s,vA.4s,vB.4s
a64_emit_fadd4:
  ST r15,r0,@afa_ret
  LA r1,0x4E20D400
  SHL r6,r5,16
  BOOL.14 r1,r1,r6
  SHL r6,r4,5
  BOOL.14 r1,r1,r6
  BOOL.14 r1,r1,r3
  CALL @common_emit32
  LD r15,r0,@afa_ret
  RET
afa_ret:
.word 0

; r1 = imm16, r3 = Rd, r4 = shift (0,16,32,48)
a64_emit_movk:
  ST r15,r0,@amk_ret
  ST r1,r0,@amk_imm
  ST r3,r0,@amk_rd
  ST r4,r0,@amk_sh
  MOVI r1,0x0000
  MOVHI r1,0xF280
  LD r5,r0,@amk_imm
  SHL r5,r5,5
  BOOL.14 r1,r1,r5
  LD r5,r0,@amk_sh
  SHR r5,r5,4
  SHL r5,r5,21
  BOOL.14 r1,r1,r5
  LD r5,r0,@amk_rd
  BOOL.14 r1,r1,r5
  CALL @common_emit32
  LD r15,r0,@amk_ret
  RET
amk_ret:
.word 0
amk_imm:
.word 0
amk_rd:
.word 0
amk_sh:
.word 0

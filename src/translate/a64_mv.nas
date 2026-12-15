; a64_mv.nas - NaN-emitted native NEON Q4xQ8 row GEMV with per-block scales.
;
; Native packed layout, one 128-weight chunk (80 bytes):
;   +0   4 f32 Q4 scales (one per 32-weight block)
;   +16  4 x 16-byte Q4 payloads (low nibble = weights 0..15, high = 16..31)
; Act chunk (144 bytes): 128 int8 Q8 acts, then 4 f32 Q8 scales.
; The generated code walks `chunks` chunks per row and `rows` rows, writes one
; f32 per row into a guest word payload.
;
; API: a64_emit_q4mv r1=weights native addr, r2=code byte ptr, r3=acts native
;      addr, r4=out guest word addr, r5=rows, r6=chunks -> r1=byte length.
.include "common.nas"
.include "a64.nas"
a64_emit_q4mv:
  ST r15,r0,@mv_ret
  ST r2,r0,@mv_start
  ST r1,r0,@mv_w
  ST r3,r0,@mv_a
  ST r4,r0,@mv_o
  ST r5,r0,@mv_r
  ST r6,r0,@mv_c

  ; x18 = weights base
  LD r1,r0,@mv_w
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,18
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@mv_w
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,18
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4

  ; x17 = acts base
  LD r1,r0,@mv_a
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,17
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@mv_a
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,17
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4

  ; x13 = rows
  LD r1,r0,@mv_r
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,13
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@mv_r
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,13
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4

  ; x10 = chunks
  LD r1,r0,@mv_c
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,10
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4

  ; x16 = out guest word address
  LD r1,r0,@mv_o
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,16
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@mv_o
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,16
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4

  ; add x16, x19, x16, lsl #3 ; add x16, x16, #2
  LA r1,0x8B100E70
  CALL @common_emit32
  ADDI r2,r2,4

  ; copy the fixed native kernel skeleton
  LA r7,@a64_mv_tmpl
  MOVI r8,72
mvc:
  LD r1,r7,0
  CALL @common_emit32
  ADDI r2,r2,4
  ADDI r7,r7,1
  SUB r8,r8,r13
  JMP[NE] @mvc

  LD r1,r0,@mv_start
  SUB r1,r2,r1
  LD r15,r0,@mv_ret
  RET
mv_ret:
.word 0
mv_start:
.word 0
mv_w:
.word 0
mv_a:
.word 0
mv_o:
.word 0
mv_r:
.word 0
mv_c:
.word 0

; Fixed A64 instructions.  Branch offsets inside the skeleton are relative and
; therefore independent of the prologue length.
a64_mv_tmpl:
 .word 0xAA1203EF,0xAA1103EB,0x4F0005E4,0xAA0B03EE,0x4F00041E,0xAA0A03EC,0x4F000418,0x4F000419
 .word 0x4F00041A,0x4F00041B,0x3DC001C8,0x3DC005C9,0x3DC009CA,0x3DC00DCB,0x3DC011CC,0x3DC015CD
 .word 0x3DC019CE,0x3DC01DCF,0x3DC001FC,0x3DC021C7,0x6E27DF9C,0x3DC005E0,0x4F0C5401,0x4F0C0421
 .word 0x4F0C0402,0x4E889438,0x4E899458,0x3DC009E0,0x4F0C5401,0x4F0C0421,0x4F0C0402,0x4E8A9439
 .word 0x4E8B9459,0x3DC00DE0,0x4F0C5401,0x4F0C0421,0x4F0C0402,0x4E8C943A,0x4E8D945A,0x3DC011E0
 .word 0x4F0C5401,0x4F0C0421,0x4F0C0402,0x4E8E943B,0x4E8F945B,0x4E21DB18,0x4E21DB39,0x4E21DB5A
 .word 0x4E21DB7B,0x4F9C9318,0x4FBC9339,0x4F9C9B5A,0x4FBC9B7B,0x4E38D7DE,0x4E39D7DE,0x4E3AD7DE
 .word 0x4E3BD7DE,0x910141EF,0x910241CE,0xF100058C,0x54FFF941,0x6E3ED7DF,0x7E30DBFF,0x1E2603E0
 .word 0xD2EFFF02,0xF29F0FE2,0xAA004042,0xF9000202,0x91002210,0xF10005AD,0x54FFF7A1,0xD65F03C0

a64_emit_q4mv_gen:
  ST r15,r0,@q4g_ret
  ST r2,r0,@q4g_start
  LA r7,@q4g_tmpl
  MOVI r8,78
q4g_l:
  LD r1,r7,0
  CALL @common_emit32
  ADDI r2,r2,4
  ADDI r7,r7,1
  SUB r8,r8,r13
  JMP[NE] @q4g_l
  LD r1,r0,@q4g_start
  SUB r1,r2,r1
  LD r15,r0,@q4g_ret
  RET
q4g_ret:
.word 0
q4g_start:
.word 0
q4g_tmpl:
 .word 0xB94006B2,0xB9400EAD,0xB94012AA,0xB94016B0,0x8B100E70,0xD2A87611,0xAA1203EF,0xAA1103EB
 .word 0x4F0005E4,0xAA0B03EE,0x4F00041E,0xAA0A03EC,0x4F000418,0x4F000419,0x4F00041A,0x4F00041B
 .word 0x3DC001C8,0x3DC005C9,0x3DC009CA,0x3DC00DCB,0x3DC011CC,0x3DC015CD,0x3DC019CE,0x3DC01DCF
 .word 0x3DC001FC,0x3DC021C7,0x6E27DF9C,0x3DC005E0,0x4F0C5401,0x4F0C0421,0x4F0C0402,0x4E889438
 .word 0x4E899458,0x3DC009E0,0x4F0C5401,0x4F0C0421,0x4F0C0402,0x4E8A9439,0x4E8B9459,0x3DC00DE0
 .word 0x4F0C5401,0x4F0C0421,0x4F0C0402,0x4E8C943A,0x4E8D945A,0x3DC011E0,0x4F0C5401,0x4F0C0421
 .word 0x4F0C0402,0x4E8E943B,0x4E8F945B,0x4E21DB18,0x4E21DB39,0x4E21DB5A,0x4E21DB7B,0x4F9C9318
 .word 0x4FBC9339,0x4F9C9B5A,0x4FBC9B7B,0x4E38D7DE,0x4E39D7DE,0x4E3AD7DE,0x4E3BD7DE,0x910141EF
 .word 0x910241CE,0xF100058C,0x54FFF941,0x6E3ED7DF,0x7E30DBFF,0x1E2603E0,0xD2EFFF02,0xF29F0FE2
 .word 0xAA004042,0xF9000202,0x91002210,0xF10005AD,0x54FFF7A1,0xD65F03C0

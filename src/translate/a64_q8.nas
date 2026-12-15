; a64_q8.nas - NaN-emitted native Q8_0 activation quantizer and dump.
;
; a64_emit_q8quant r1=src guest word addr (f32 payloads), r2=code byte ptr,
;   r3=native dst, r4=blocks -> r1=byte length.
; Native dst is 144 bytes per 4 blocks: 128 int8 acts then 4 f32 scales.
; Padding blocks/scales in the last chunk are zeroed.
.include "common.nas"
.include "a64.nas"
a64_emit_q8quant:
  ST r15,r0,@q8_ret
  ST r2,r0,@q8_start
  ST r1,r0,@q8_src
  ST r3,r0,@q8_dst
  ST r4,r0,@q8_blocks

  ; zero bytes = ceil(blocks/4)*144
  LD r1,r0,@q8_blocks
  MOVI r5,3
  ADD r1,r1,r5
  SHR r1,r1,2
  MOVI r5,144
  MUL r1,r1,r5
  ST r1,r0,@q8_zero

  ; x18 = x19 + srcword*8 + 2
  LD r1,r0,@q8_src
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,18
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@q8_src
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,18
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4
  LA r1,0x8B120E72
  CALL @common_emit32
  ADDI r2,r2,4

  ; x17 = dst
  LD r1,r0,@q8_dst
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,17
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@q8_dst
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,17
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4

  ; x16 = blocks
  LD r1,r0,@q8_blocks
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,16
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@q8_blocks
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,16
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4

  ; x12 = zero bytes
  LD r1,r0,@q8_zero
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,12
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@q8_zero
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,12
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4

  ; s2 = 127.0
  MOVI r1,0x42FE
  MOVI r3,0
  MOVI r4,16
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LA r1,0x1E270002      ; fmov s2,w0
  CALL @common_emit32
  ADDI r2,r2,4

  LA r7,@a64_q8_tmpl
  MOVI r8,50
q8c:
  LD r1,r7,0
  CALL @common_emit32
  ADDI r2,r2,4
  ADDI r7,r7,1
  SUB r8,r8,r13
  JMP[NE] @q8c

  LD r1,r0,@q8_start
  SUB r1,r2,r1
  LD r15,r0,@q8_ret
  RET
q8_ret:
.word 0
q8_start:
.word 0
q8_src:
.word 0
q8_dst:
.word 0
q8_blocks:
.word 0
q8_zero:
.word 0

; ---- dump: native bytes -> guest word payloads (4 bytes/word) ----
; a64_emit_dump r1=native src, r2=code ptr, r3=guest word dst, r4=words
a64_emit_dump:
  ST r15,r0,@dp_ret
  ST r2,r0,@dp_start
  ST r1,r0,@dp_src
  ST r3,r0,@dp_dst
  ST r4,r0,@dp_words
  LD r1,r0,@dp_src
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,0
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@dp_src
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,0
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4
  LD r1,r0,@dp_dst
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,1
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@dp_dst
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,1
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4
  LD r1,r0,@dp_words
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,2
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LA r1,0x8B010E61      ; add x1,x19,x1,lsl#3
  CALL @common_emit32
  ADDI r2,r2,4
  LA r7,@a64_dp_tmpl
  MOVI r8,7
dpc:
  LD r1,r7,0
  CALL @common_emit32
  ADDI r2,r2,4
  ADDI r7,r7,1
  SUB r8,r8,r13
  JMP[NE] @dpc
  LD r1,r0,@dp_start
  SUB r1,r2,r1
  LD r15,r0,@dp_ret
  RET
dp_ret:
.word 0
dp_start:
.word 0
dp_src:
.word 0
dp_dst:
.word 0
dp_words:
.word 0

a64_q8_tmpl:
 .word 0xAA1103EA,0x4F000400,0x3C810540,0xF100418C,0x54FFFFC1,0x9102022F,0x5280008D,0xAA1203EA
 .word 0x52800409,0x4F000400,0xF9400141,0xD350FC21,0x1E270021,0x1E20C021,0x1E214800,0x9100214A
 .word 0x71000529,0x54FFFF21,0x1E202008,0x54000081,0x4F000403,0x4F000404,0x14000003,0x1E221803
 .word 0x1E201844,0xBD0001E3,0x910011EF,0xAA1203EA,0x52800409,0xF9400141,0xD350FC21,0x1E270021
 .word 0x1E240821,0x1E244021,0x1E380020,0x39000220,0x91000631,0x9100214A,0x71000529,0x54FFFEC1
 .word 0x91040252,0xF1000610,0x540000E0,0x710005AD,0x54FFFB61,0x91004231,0x9102022F,0x5280008D
 .word 0x17FFFFD7,0xD65F03C0

; ldr w3,[x0],#4 ; str w3,[x1,#2] ; add x1,#8 ; subs x2,#1 ; b.ne ; ret
a64_dp_tmpl:
 .word 0xB8404403,0xD370BC63,0xF9000023,0x91002021,0xF1000442,0x54FFFF61,0xD65F03C0

; ---- native NEON Q8xQ8 row GEMV (token_embd / logits) ----
; API same as a64_emit_q4mv. Native weight chunk: 16B f32 scales + 4 x 32B
; int8 payloads (144B); activation chunk: 128 int8 + 4 f32 scales (144B).
a64_emit_q8mv:
  ST r15,r0,@q8mv_ret
  ST r2,r0,@q8mv_start
  ST r1,r0,@q8mv_w
  ST r3,r0,@q8mv_a
  ST r4,r0,@q8mv_o
  ST r5,r0,@q8mv_r
  ST r6,r0,@q8mv_c

  ; x18 = weights base
  LD r1,r0,@q8mv_w
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,18
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@q8mv_w
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,18
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4

  ; x17 = acts base
  LD r1,r0,@q8mv_a
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,17
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@q8mv_a
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,17
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4

  ; x13 = rows
  LD r1,r0,@q8mv_r
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,13
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@q8mv_r
  SHR r1,r1,16
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,13
  MOVI r4,16
  CALL @a64_emit_movk
  ADDI r2,r2,4

  ; x10 = chunks
  LD r1,r0,@q8mv_c
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,10
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4

  ; x16 = out guest word address
  LD r1,r0,@q8mv_o
  MOVI r10,0xFFFF
  BOOL.8 r1,r1,r10
  MOVI r3,16
  MOVI r4,0
  CALL @a64_emit_movz
  ADDI r2,r2,4
  LD r1,r0,@q8mv_o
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
  LA r7,@a64_q8mv_tmpl
  MOVI r8,63
q8mvc:
  LD r1,r7,0
  CALL @common_emit32
  ADDI r2,r2,4
  ADDI r7,r7,1
  SUB r8,r8,r13
  JMP[NE] @q8mvc

  LD r1,r0,@q8mv_start
  SUB r1,r2,r1
  LD r15,r0,@q8mv_ret
  RET

q8mv_ret:
.word 0
q8mv_start:
.word 0
q8mv_w:
.word 0
q8mv_a:
.word 0
q8mv_o:
.word 0
q8mv_r:
.word 0
q8mv_c:
.word 0

a64_q8mv_tmpl:
 .word 0xAA1203EF,0xAA1103EB,0xAA0B03EE,0x4F00041E,0xAA0A03EC,0x4F000418,0x4F000419,0x4F00041A
 .word 0x4F00041B,0x3DC001FC,0x3DC021C7,0x6E27DF9C,0x3DC001C8,0x3DC005C9,0x3DC009CA,0x3DC00DCB
 .word 0x3DC011CC,0x3DC015CD,0x3DC019CE,0x3DC01DCF,0x3DC005E0,0x3DC009E1,0x4E889418,0x4E899438
 .word 0x3DC00DE2,0x3DC011E3,0x4E8A9459,0x4E8B9479,0x3DC015E4,0x3DC019E5,0x4E8C949A,0x4E8D94BA
 .word 0x3DC01DE6,0x3DC021E7,0x4E8E94DB,0x4E8F94FB,0x4E21DB18,0x4E21DB39,0x4E21DB5A,0x4E21DB7B
 .word 0x4F9C9318,0x4FBC9339,0x4F9C9B5A,0x4FBC9B7B,0x4E38D7DE,0x4E39D7DE,0x4E3AD7DE,0x4E3BD7DE
 .word 0x910241EF,0x910241CE,0xF100058C,0x54FFFA41,0x6E3ED7DF,0x7E30DBFF,0x1E2603E0,0xD2EFFF02
 .word 0xF29F0FE2,0xAA004042,0xF9000202,0x91002210,0xF10005AD,0x54FFF8A1,0xD65F03C0

a64_emit_q8mv_gen:
  ST r15,r0,@q8g_ret
  ST r2,r0,@q8g_start
  LA r7,@q8g_tmpl
  MOVI r8,69
q8g_l:
  LD r1,r7,0
  CALL @common_emit32
  ADDI r2,r2,4
  ADDI r7,r7,1
  SUB r8,r8,r13
  JMP[NE] @q8g_l
  LD r1,r0,@q8g_start
  SUB r1,r2,r1
  LD r15,r0,@q8g_ret
  RET
q8g_ret:
.word 0
q8g_start:
.word 0
q8g_tmpl:
 .word 0xB94006B2,0xB9400EAD,0xB94012AA,0xB94016B0,0x8B100E70,0xD2A87611,0xAA1203EF,0xAA1103EB
 .word 0xAA0B03EE,0x4F00041E,0xAA0A03EC,0x4F000418,0x4F000419,0x4F00041A,0x4F00041B,0x3DC001FC
 .word 0x3DC021C7,0x6E27DF9C,0x3DC001C8,0x3DC005C9,0x3DC009CA,0x3DC00DCB,0x3DC011CC,0x3DC015CD
 .word 0x3DC019CE,0x3DC01DCF,0x3DC005E0,0x3DC009E1,0x4E889418,0x4E899438,0x3DC00DE2,0x3DC011E3
 .word 0x4E8A9459,0x4E8B9479,0x3DC015E4,0x3DC019E5,0x4E8C949A,0x4E8D94BA,0x3DC01DE6,0x3DC021E7
 .word 0x4E8E94DB,0x4E8F94FB,0x4E21DB18,0x4E21DB39,0x4E21DB5A,0x4E21DB7B,0x4F9C9318,0x4FBC9339
 .word 0x4F9C9B5A,0x4FBC9B7B,0x4E38D7DE,0x4E39D7DE,0x4E3AD7DE,0x4E3BD7DE,0x910241EF,0x910241CE
 .word 0xF100058C,0x54FFFA41,0x6E3ED7DF,0x7E30DBFF,0x1E2603E0,0xD2EFFF02,0xF29F0FE2,0xAA004042
 .word 0xF9000202,0x91002210,0xF10005AD,0x54FFF8A1,0xD65F03C0

a64_emit_q8quant_gen:
  ST r15,r0,@q8qg_ret
  ST r2,r0,@q8qg_start
  LA r7,@q8qg_tmpl
  MOVI r8,60
q8qg_l:
  LD r1,r7,0
  CALL @common_emit32
  ADDI r2,r2,4
  ADDI r7,r7,1
  SUB r8,r8,r13
  JMP[NE] @q8qg_l
  LD r1,r0,@q8qg_start
  SUB r1,r2,r1
  LD r15,r0,@q8qg_ret
  RET
q8qg_ret:
.word 0
q8qg_start:
.word 0
q8qg_tmpl:
 .word 0xB94006B2,0x8B120E72,0xB9400EB0,0xD2A87611,0x11000E0C,0x53027D8C,0x52801209,0x1B097D8C
 .word 0xD2A85FC0,0x1E270002,0xAA1103EA,0x4F000400,0x3C810540,0xF100418C,0x54FFFFC1,0x9102022F
 .word 0x5280008D,0xAA1203EA,0x52800409,0x4F000400,0xF9400141,0xD350FC21,0x1E270021,0x1E20C021
 .word 0x1E214800,0x9100214A,0x71000529,0x54FFFF21,0x1E202008,0x54000081,0x4F000403,0x4F000404
 .word 0x14000003,0x1E221803,0x1E201844,0xBD0001E3,0x910011EF,0xAA1203EA,0x52800409,0xF9400141
 .word 0xD350FC21,0x1E270021,0x1E240821,0x1E244021,0x1E380020,0x39000220,0x91000631,0x9100214A
 .word 0x71000529,0x54FFFEC1,0x91040252,0xF1000610,0x540000E0,0x710005AD,0x54FFFB61,0x91004231
 .word 0x9102022F,0x5280008D,0x17FFFFD7,0xD65F03C0

a64_emit_q8deq:
  ST r15,r0,@q8dq_ret
  ST r2,r0,@q8dq_start
  LA r7,@q8dq_tmpl
  MOVI r8,25
q8dq_l:
  LD r1,r7,0
  CALL @common_emit32
  ADDI r2,r2,4
  ADDI r7,r7,1
  SUB r8,r8,r13
  JMP[NE] @q8dq_l
  LD r1,r0,@q8dq_start
  SUB r1,r2,r1
  LD r15,r0,@q8dq_ret
  RET
q8dq_ret:
.word 0
q8dq_start:
.word 0
q8dq_tmpl:
 .word 0xB94006B2,0xAA1203EF,0x91004252,0xB9400EB0,0x8B100E71,0xB94012AD,0x5280008E,0xBC4045E2
 .word 0x52800409,0x38C01640,0x1E220001,0x1E220821,0x1E260020,0xD370BC00,0xF8008620,0x71000529
 .word 0x54FFFF21,0x710005CE,0x54000081,0xAA1203EF,0x91004252,0x5280008E,0xF10005AD,0x54FFFE01
 .word 0xD65F03C0

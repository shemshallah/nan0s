; nq4.nas - packed Q4_0/Q8_0 blocks, exact dequant and dot/GEMV (F6).
;
; Layout (guest words, 32 weights per block).  The block stride is word
; aligned and the scale is f32 so the path is exact on the NaN FPU; a real
; GGUF loader will convert llama.cpp's f16 scale to f32 at import time.  This
; is a deliberate, documented simplification: f32 scale + integer payloads
; make every expected value hand-computable, and converting an f16 scale only
; rounds once at load, before any dot product.
;
; Q4_0 block (5 words = 20 payload bytes):
;   word 0   f32 scale bits
;   words 1..4  16 packed bytes, 4 bytes/word, little-endian byte order.
;     byte j (j=0..15) low nibble  = q[j]     (signed 4-bit, value-8)
;                      high nibble = q[16+j]  (signed 4-bit, value-8)
;   dequant(q[i]) = scale * (nibble - 8)
;
; Q4_1 block (6 words = 24 payload bytes, expanded from GGUF's f16 d/m):
;   word 0 f32 d, word 1 f32 m, words 2..5 16 packed bytes.
;   Same nibble order as Q4_0; dequant(q[i]) = d*q + m, q unsigned 0..15.
;
; Q4_K super-block (36 words = 144 bytes, 256 weights):
;   bytes 0..1   f16 super-scale d       bytes 2..3  f16 super-min dmin
;   bytes 4..15  12 packed 6-bit scale/min bytes
;   bytes 16..143 128 bytes, 256 4-bit weights
; Dequant for sub-block j (32 weights) with scale s and min m:
;   y = f16(d)*s*q - f16(dmin)*m, q in 0..15.
; The nibble layout is llama.cpp's: each 64-weight group uses 32 qs bytes;
; even sub-blocks take the low nibble, odd sub-blocks the high nibble.
;
; Q6_K super-block (210 bytes, 256 weights, byte-addressed):
;   bytes 0..127 ql, 128..191 qh, 192..207 16 signed 8-bit scales,
;   208..209 f16 d.  q = 6-bit signed value; y = d*scale*(q-32).
; Block stride is 210 bytes, so the block pointer is a byte address.
;
; Q8_0 block (9 words = 36 payload bytes):
;   word 0   f32 scale bits
;   words 1..8  32 signed bytes, 4 bytes/word, little-endian byte order.
;   dequant(q[i]) = scale * int8(q[i])
;
; A "block pointer" is a guest word address.  Q4 blocks advance by 5 words,
; Q8 blocks by 9.  Activations are an array of f32 bits, 1 word/element.
;
; API:
;   nq_f16_to_f32 r1=u16 -> r1=f32 bits (exact; subnormal/inf/NaN included)
;   nq4_dequant r1=block r2=index -> r1=f32 bits (NaN if index >= 32)
;   nq4_1_dequant r1=block r2=index -> r1=f32 bits (NaN if index >= 32)
;   nq4_1_dot32 r1=block r2=acts -> r1=f32 dot bits
;   nq4_1_gemv r1=blocks r2=rows r3=acts r4=out -> 0/-1
;   nq4k_dequant r1=block r2=index -> r1=f32 bits (NaN if index >= 256)
;   nq6k_dequant r1=byte address r2=index -> r1=f32 bits (NaN if index >= 256)
;   nq6k_dot256 r1=byte address r2=acts -> r1=f32 dot bits
;   nq6k_gemv r1=byte address r2=rows r3=acts r4=out r5=stride bytes -> 0/-1
;   nq4k_dot256 r1=block r2=acts -> r1=f32 dot bits
;   nq4k_gemv r1=blocks r2=rows r3=acts r4=out -> 0/-1
;   nq8_dequant r1=block r2=index -> r1=f32 bits (NaN if index >= 32)
;   nq4_dot32   r1=block r2=acts -> r1=f32 dot bits
;   nq8_dot32   r1=block r2=acts -> r1=f32 dot bits
;   nq4_gemv    r1=blocks r2=nblocks r3=acts r4=out -> 0/-1
;   nq8_gemv    r1=blocks r2=nblocks r3=acts r4=out -> 0/-1
;   nq*_gemv_n  r1=blocks r2=rows r3=blocks_per_row r4=acts r5=out -> 0/-1
;
; All arithmetic is IEEE f32.  Scales and activations in the gate are exact
; binary fractions and weights are small integers, so every product and sum
; is exactly representable; the expected bit patterns are fixed.

.include "n64.nas"

.equ NQ_TMP 0x6000

; r1=word r2=byte position 0..3 -> r1=byte
nq_byte:
  CMP r2,r0
  JMP[EQ] @nq_b0
  MOVI r3,1
  CMP r2,r3
  JMP[EQ] @nq_b1
  MOVI r3,2
  CMP r2,r3
  JMP[EQ] @nq_b2
  SHR r1,r1,24
  MOVI r2,0xFF
  BOOL.8 r1,r1,r2
  RET
nq_b0:
  MOVI r2,0xFF
  BOOL.8 r1,r1,r2
  RET
nq_b1:
  SHR r1,r1,8
  MOVI r2,0xFF
  BOOL.8 r1,r1,r2
  RET
nq_b2:
  SHR r1,r1,16
  MOVI r2,0xFF
  BOOL.8 r1,r1,r2
  RET


; ---------------------------------------------------------------------------
; nq_f16_to_f32: shared exact f16 -> f32 conversion (n64_f16_to_f32).
nq_f16_to_f32:
  JMP @n64_f16_to_f32

; r1=block r2=index -> r1=f32 dequant bits
nq4_dequant:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+16
  ST r2,r0,#NQ_TMP+17
  MOVI r3,32
  CMP r2,r3
  JMP[GE] @nq4_d_bad
  ; byte index and nibble half
  MOVI r3,16
  CMP r2,r3
  JMP[GE] @nq4_d_hi
  ADD r4,r2,r0
  MOVI r5,0
  JMP @nq4_d_sel
nq4_d_hi:
  SUB r4,r2,r3
  MOVI r5,1
nq4_d_sel:
  ST r4,r0,#NQ_TMP+18
  ST r5,r0,#NQ_TMP+19
  ; packed word = block[1 + (byteidx >> 2)]
  SHR r6,r4,2
  ADDI r6,r6,1
  LD r7,r0,#NQ_TMP+16
  ADD r6,r7,r6
  LD r7,r6,0
  ; byte position = byteidx & 3
  MOVI r8,3
  BOOL.8 r2,r4,r8
  ADD r1,r7,r0
  CALL @nq_byte
  ST r1,r0,#NQ_TMP+20
  LD r2,r0,#NQ_TMP+19
  CMP r2,r0
  JMP[EQ] @nq4_d_low
  SHR r1,r1,4
nq4_d_low:
  MOVI r2,0x0F
  BOOL.8 r1,r1,r2
  ADDI r1,r1,-8
  CVTIF r1,r1
  LD r2,r0,#NQ_TMP+16
  LD r2,r2,0
  FMUL r1,r1,r2
  JMP @nq4_d_out
nq4_d_bad:
  LA r1,0x7FC00000
nq4_d_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nq4_1_dequant r1=block (6-word expanded Q4_1) r2=index 0..31
;   -> r1=f32 bits (0x7FC00000 when index >= 32).  y = d*q + m.
nq4_1_dequant:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+16
  ST r2,r0,#NQ_TMP+17
  MOVI r3,32
  CMP r2,r3
  JMP[GE] @nq41_d_bad
  ; q index: low nibble for 0..15, high nibble for 16..31
  MOVI r3,16
  CMP r2,r3
  JMP[GE] @nq41_d_hi
  ADD r4,r2,r0
  ST r0,r0,#NQ_TMP+19
  JMP @nq41_d_have
nq41_d_hi:
  SUB r4,r2,r3
  MOVI r5,1
  ST r5,r0,#NQ_TMP+19
nq41_d_have:
  ; byte address = block + (2 + (qidx>>2))*4 + (qidx&3)
  SHR r6,r4,2
  ADDI r6,r6,2
  LD r7,r0,#NQ_TMP+16
  ADD r6,r7,r6
  LD r7,r6,0
  MOVI r8,3
  BOOL.8 r2,r4,r8
  ADD r1,r7,r0
  CALL @nq_byte
  LD r2,r0,#NQ_TMP+19
  CMP r2,r0
  JMP[EQ] @nq41_d_low
  SHR r1,r1,4
nq41_d_low:
  MOVI r2,0x0F
  BOOL.8 r1,r1,r2
  CVTIF r1,r1
  LD r2,r0,#NQ_TMP+16
  LD r2,r2,0
  FMUL r1,r1,r2
  LD r2,r0,#NQ_TMP+16
  LD r2,r2,1
  FADD r1,r1,r2
  JMP @nq41_d_out
nq41_d_bad:
  LA r1,0x7FC00000
nq41_d_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nq4_1_dot32 r1=block r2=acts f32 -> r1=f32 dot bits.
; Accumulates y_i*a_i in i=0..31 order, y = d*q + m.
nq4_1_dot32:
  ST r15,r14,0
  LD r8,r1,0
  LD r9,r1,1
  LD r4,r1,2
  LD r5,r1,3
  LD r6,r1,4
  LD r7,r1,5
  MOVI r10,0
  ADD r11,r2,r0
  ADD r2,r4,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,0
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,1
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,2
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,3
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r2,r5,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,4
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,5
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,6
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,7
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r2,r6,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,8
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,9
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,10
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,11
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r2,r7,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,12
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,13
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,14
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,15
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,16
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,17
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,18
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,19
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,20
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,21
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,22
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,23
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,24
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,25
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,26
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,27
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,28
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,29
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,30
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,31
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r1,r10,r0
  LD r15,r14,0
  RET
; nq4_1_gemv r1=blocks r2=rows r3=acts r4=out -> 0/-1
nq4_1_gemv:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+30
  ST r2,r0,#NQ_TMP+31
  ST r3,r0,#NQ_TMP+32
  ST r4,r0,#NQ_TMP+33
  CMP r2,r0
  JMP[LE] @nq41_g_bad
  ST r0,r0,#NQ_TMP+34
nq41_g_l:
  LD r4,r0,#NQ_TMP+34
  LD r5,r0,#NQ_TMP+31
  CMP r4,r5
  JMP[GE] @nq41_g_ok
  LD r1,r0,#NQ_TMP+30
  MOVI r2,6
  MUL r3,r4,r2
  ADD r1,r1,r3
  LD r2,r0,#NQ_TMP+32
  CALL @nq4_1_dot32
  LD r3,r0,#NQ_TMP+33
  LD r4,r0,#NQ_TMP+34
  ADD r3,r3,r4
  ST r1,r3,0
  LD r4,r0,#NQ_TMP+34
  ADD r4,r4,r13
  ST r4,r0,#NQ_TMP+34
  JMP @nq41_g_l
nq41_g_ok:
  MOVI r1,0
  JMP @nq41_g_out
nq41_g_bad:
  LA r1,0xFFFFFFFF
nq41_g_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nq4k_dequant r1=block (36-word Q4_K super-block) r2=index 0..255
;   -> r1=f32 bits (0x7FC00000 when index >= 256).
; The block is copied to NQ_TMP+40..+75 so byte extraction is uniform.
.equ NQ4K_TMP   40
.equ NQ4K_D     0x6050
.equ NQ4K_DMIN     0x6051
.equ NQ4K_SC     0x6052
.equ NQ4K_MN     0x6053
.equ NQ4K_J     0x6054
.equ NQ4K_L     0x6055
.equ NQ4K_PK     0x6056
.equ NQ4K_Q     0x6057
.equ NQ4K_QF     0x6058
.equ NQ4K_DS     0x6059
.equ NQ4K_MM     0x605A

; r1=word index 0..35 r2=byte position 0..3 -> r1=byte
nq4k_byte:
  LA r3,#NQ_TMP
  ADDI r3,r3,#NQ4K_TMP
  ADD r1,r1,r3
  LD r1,r1,0
  JMP @nq_byte

nq4k_dequant:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+0
  ST r2,r0,#NQ_TMP+1
  MOVI r3,256
  CMP r2,r3
  JMP[GE] @nq4k_bad

  ; copy 36 words to scratch
  LD r1,r0,#NQ_TMP+0
  LA r3,#NQ_TMP
  ADDI r3,r3,#NQ4K_TMP
  MOVI r5,36
nq4k_cp:
  CMP r5,r0
  JMP[EQ] @nq4k_cpd
  LD r4,r1,0
  ST r4,r3,0
  ADD r1,r1,r13
  ADD r3,r3,r13
  SUB r5,r5,r13
  JMP @nq4k_cp
nq4k_cpd:

  ; d = f16(bytes 0..1)
  MOVI r1,0
  MOVI r2,0
  CALL @nq4k_byte
  ST r1,r0,#NQ_TMP+2
  MOVI r1,0
  MOVI r2,1
  CALL @nq4k_byte
  SHL r1,r1,8
  LD r3,r0,#NQ_TMP+2
  BOOL.14 r1,r1,r3
  CALL @nq_f16_to_f32
  ST r1,r0,#NQ4K_D

  ; dmin = f16(bytes 2..3)
  MOVI r1,0
  MOVI r2,2
  CALL @nq4k_byte
  ST r1,r0,#NQ_TMP+2
  MOVI r1,0
  MOVI r2,3
  CALL @nq4k_byte
  SHL r1,r1,8
  LD r3,r0,#NQ_TMP+2
  BOOL.14 r1,r1,r3
  CALL @nq_f16_to_f32
  ST r1,r0,#NQ4K_DMIN

  ; j = index >> 5, l = index & 31
  LD r1,r0,#NQ_TMP+1
  SHR r2,r1,5
  ST r2,r0,#NQ4K_J
  MOVI r3,31
  BOOL.8 r1,r1,r3
  ST r1,r0,#NQ4K_L

  ; 6-bit scale/min: j<4 uses scales[j] / scales[j+4];
  ; j>=4 packs four high bits into scales[j-4] / scales[j].
  LD r2,r0,#NQ4K_J
  MOVI r3,4
  CMP r2,r3
  JMP[GE] @nq4k_sc_hi
  MOVI r1,1
  LD r2,r0,#NQ4K_J
  CALL @nq4k_byte
  MOVI r3,63
  BOOL.8 r1,r1,r3
  ST r1,r0,#NQ4K_SC
  MOVI r1,2
  LD r2,r0,#NQ4K_J
  CALL @nq4k_byte
  MOVI r3,63
  BOOL.8 r1,r1,r3
  ST r1,r0,#NQ4K_MN
  JMP @nq4k_sc_d
nq4k_sc_hi:
  ; packed = scales[j+4] (word 3, byte j-4)
  MOVI r1,3
  LD r2,r0,#NQ4K_J
  ADDI r2,r2,-4
  CALL @nq4k_byte
  ST r1,r0,#NQ4K_PK
  ; scale = (packed & 15) | ((scales[j-4] >> 6) << 4)
  MOVI r3,15
  BOOL.8 r1,r1,r3
  ST r1,r0,#NQ_TMP+2
  MOVI r1,1
  LD r2,r0,#NQ4K_J
  ADDI r2,r2,-4
  CALL @nq4k_byte
  SHR r1,r1,6
  SHL r1,r1,4
  LD r3,r0,#NQ_TMP+2
  BOOL.14 r1,r1,r3
  ST r1,r0,#NQ4K_SC
  ; min = (packed >> 4) | ((scales[j] >> 6) << 4)
  LD r1,r0,#NQ4K_PK
  SHR r1,r1,4
  ST r1,r0,#NQ_TMP+2
  MOVI r1,2
  LD r2,r0,#NQ4K_J
  CALL @nq4k_byte
  SHR r1,r1,6
  SHL r1,r1,4
  LD r3,r0,#NQ_TMP+2
  BOOL.14 r1,r1,r3
  ST r1,r0,#NQ4K_MN
nq4k_sc_d:

  ; q byte = qs[32*(j/2) + l] at block byte 16 + that
  LD r1,r0,#NQ4K_J
  SHR r1,r1,1
  SHL r1,r1,5
  LD r2,r0,#NQ4K_L
  ADD r1,r1,r2
  ADDI r1,r1,16
  SHR r2,r1,2
  ST r2,r0,#NQ_TMP+2
  MOVI r3,3
  BOOL.8 r2,r1,r3
  LD r1,r0,#NQ_TMP+2
  CALL @nq4k_byte
  ST r1,r0,#NQ4K_Q
  ; odd sub-block uses the high nibble
  LD r2,r0,#NQ4K_J
  MOVI r3,1
  BOOL.8 r2,r2,r3
  CMP r2,r0
  JMP[EQ] @nq4k_q_lo
  LD r1,r0,#NQ4K_Q
  SHR r1,r1,4
  JMP @nq4k_q_done
nq4k_q_lo:
  LD r1,r0,#NQ4K_Q
  MOVI r3,15
  BOOL.8 r1,r1,r3
nq4k_q_done:
  CVTIF r1,r1
  ST r1,r0,#NQ4K_QF
  ; dscale = d * scale, mmin = dmin * min
  LD r1,r0,#NQ4K_D
  LD r2,r0,#NQ4K_SC
  CVTIF r2,r2
  FMUL r1,r1,r2
  ST r1,r0,#NQ4K_DS
  LD r1,r0,#NQ4K_DMIN
  LD r2,r0,#NQ4K_MN
  CVTIF r2,r2
  FMUL r1,r1,r2
  ST r1,r0,#NQ4K_MM
  ; y = qf*dscale - mmin
  LD r1,r0,#NQ4K_QF
  LD r2,r0,#NQ4K_DS
  FMUL r1,r1,r2
  LD r2,r0,#NQ4K_MM
  FSUB r1,r1,r2
  JMP @nq4k_out
nq4k_bad:
  LA r1,0x7FC00000
nq4k_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nq4k_dot256 r1=block r2=acts -> r1=f32 dot bits.
; Exact reference accumulation in i=0..255 order; the fused product path can
; replace the per-weight dequant calls once this is green.
nq4k_dot256:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+96
  ST r2,r0,#NQ_TMP+97
  ST r0,r0,#NQ_TMP+98       ; i
  ST r0,r0,#NQ_TMP+99       ; acc
nq4k_dt_l:
  LD r4,r0,#NQ_TMP+98
  MOVI r5,256
  CMP r4,r5
  JMP[GE] @nq4k_dt_done
  LD r1,r0,#NQ_TMP+96
  LD r2,r0,#NQ_TMP+98
  CALL @nq4k_dequant
  ST r1,r0,#NQ_TMP+100
  LD r2,r0,#NQ_TMP+97
  LD r3,r0,#NQ_TMP+98
  ADD r2,r2,r3
  LD r2,r2,0
  LD r1,r0,#NQ_TMP+100
  FMUL r1,r1,r2
  LD r2,r0,#NQ_TMP+99
  FADD r2,r2,r1
  ST r2,r0,#NQ_TMP+99
  LD r4,r0,#NQ_TMP+98
  ADD r4,r4,r13
  ST r4,r0,#NQ_TMP+98
  JMP @nq4k_dt_l
nq4k_dt_done:
  LD r1,r0,#NQ_TMP+99
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; nq4k_gemv r1=blocks r2=rows r3=acts r4=out -> 0/-1
nq4k_gemv:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+102
  ST r2,r0,#NQ_TMP+103
  ST r3,r0,#NQ_TMP+104
  ST r4,r0,#NQ_TMP+105
  CMP r2,r0
  JMP[LE] @nq4k_g_bad
  ST r0,r0,#NQ_TMP+106
nq4k_g_l:
  LD r4,r0,#NQ_TMP+106
  LD r5,r0,#NQ_TMP+103
  CMP r4,r5
  JMP[GE] @nq4k_g_ok
  LD r1,r0,#NQ_TMP+102
  MOVI r2,36
  MUL r3,r4,r2
  ADD r1,r1,r3
  LD r2,r0,#NQ_TMP+104
  CALL @nq4k_dot256
  LD r3,r0,#NQ_TMP+105
  LD r4,r0,#NQ_TMP+106
  ADD r3,r3,r4
  ST r1,r3,0
  LD r4,r0,#NQ_TMP+106
  ADD r4,r4,r13
  ST r4,r0,#NQ_TMP+106
  JMP @nq4k_g_l
nq4k_g_ok:
  MOVI r1,0
  JMP @nq4k_g_out
nq4k_g_bad:
  LA r1,0xFFFFFFFF
nq4k_g_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nq6k_dequant r1=byte address of a 210-byte Q6_K block r2=index 0..255
;   -> r1=f32 bits (0x7FC00000 when index >= 256).
nq6k_dequant:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+120
  ST r2,r0,#NQ_TMP+121
  MOVI r3,256
  CMP r2,r3
  JMP[GE] @nq6k_bad
  ; d = f16 at byte 208
  LD r3,r0,#NQ_TMP+120
  ADDI r3,r3,208
  LDB r1,r3,0
  LDB r2,r3,1
  SHL r2,r2,8
  BOOL.14 r1,r1,r2
  CALL @nq_f16_to_f32
  ST r1,r0,#NQ_TMP+122

  ; n=idx>>7, r=idx&127, l=r&31, part=r>>5, is=l>>4
  LD r1,r0,#NQ_TMP+121
  SHR r2,r1,7
  ST r2,r0,#NQ_TMP+123       ; n
  MOVI r3,127
  BOOL.8 r1,r1,r3
  ST r1,r0,#NQ_TMP+124       ; r
  MOVI r3,31
  BOOL.8 r2,r1,r3
  ST r2,r0,#NQ_TMP+125       ; l
  SHR r3,r1,5
  ST r3,r0,#NQ_TMP+126       ; part
  SHR r2,r2,4
  ST r2,r0,#NQ_TMP+127       ; is

  ; ql_off = n*64 + l + (part&1)*32
  LD r1,r0,#NQ_TMP+123
  SHL r1,r1,6
  LD r2,r0,#NQ_TMP+125
  ADD r1,r1,r2
  LD r3,r0,#NQ_TMP+126
  MOVI r4,1
  BOOL.8 r3,r3,r4
  SHL r3,r3,5
  ADD r1,r1,r3
  LD r3,r0,#NQ_TMP+120
  ADD r3,r3,r1
  LDB r1,r3,0
  ST r1,r0,#NQ_TMP+128       ; ql byte
  ; qh_off = 128 + n*32 + l
  LD r1,r0,#NQ_TMP+123
  SHL r1,r1,5
  ADDI r1,r1,128
  LD r2,r0,#NQ_TMP+125
  ADD r1,r1,r2
  LD r3,r0,#NQ_TMP+120
  ADD r3,r3,r1
  LDB r2,r3,0
  ST r2,r0,#NQ_TMP+129       ; qh byte
  ; sc_off = 192 + n*8 + is + 2*part
  LD r1,r0,#NQ_TMP+123
  SHL r1,r1,3
  ADDI r1,r1,192
  LD r2,r0,#NQ_TMP+127
  ADD r1,r1,r2
  LD r2,r0,#NQ_TMP+126
  ADD r1,r1,r2
  ADD r1,r1,r2
  LD r3,r0,#NQ_TMP+120
  ADD r3,r3,r1
  LDB r1,r3,0
  ST r1,r0,#NQ_TMP+130       ; scale byte
  ; sign-extend scale
  MOVI r2,128
  CMP r1,r2
  JMP[LT] @nq6k_sc_ok
  SUB r1,r1,r2
  SUB r1,r1,r2
nq6k_sc_ok:
  ST r1,r0,#NQ_TMP+131

  ; combine ql/qh by part
  LD r1,r0,#NQ_TMP+128
  LD r2,r0,#NQ_TMP+129
  LD r3,r0,#NQ_TMP+126
  CMP r3,r0
  JMP[EQ] @nq6k_p0
  MOVI r4,1
  CMP r3,r4
  JMP[EQ] @nq6k_p1
  MOVI r4,2
  CMP r3,r4
  JMP[EQ] @nq6k_p2
  ; part 3: (ql>>4) | (((qh>>6)&3)<<4)
  SHR r1,r1,4
  SHR r2,r2,6
  MOVI r4,3
  BOOL.8 r2,r2,r4
  SHL r2,r2,4
  JMP @nq6k_q
nq6k_p2:
  SHR r1,r1,4
  SHR r2,r2,4
  MOVI r4,3
  BOOL.8 r2,r2,r4
  SHL r2,r2,4
  JMP @nq6k_q
nq6k_p1:
  SHR r2,r2,2
  MOVI r4,3
  BOOL.8 r2,r2,r4
  SHL r2,r2,4
  JMP @nq6k_q
nq6k_p0:
  MOVI r4,15
  BOOL.8 r1,r1,r4
  MOVI r4,3
  BOOL.8 r2,r2,r4
  SHL r2,r2,4
nq6k_q:
  MOVI r4,15
  BOOL.8 r1,r1,r4
  BOOL.14 r1,r1,r2
  ADDI r1,r1,-32
  CVTIF r1,r1
  ST r1,r0,#NQ_TMP+132       ; qf
  ; y = d * scale * q
  LD r1,r0,#NQ_TMP+122
  LD r2,r0,#NQ_TMP+131
  CVTIF r2,r2
  FMUL r1,r1,r2
  LD r2,r0,#NQ_TMP+132
  FMUL r1,r1,r2
  JMP @nq6k_out
nq6k_bad:
  LA r1,0x7FC00000
nq6k_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nq6k_dot256 r1=byte address r2=acts -> f32 dot bits.  Exact reference
; accumulation in i=0..255 order.
nq6k_dot256:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+140
  ST r2,r0,#NQ_TMP+141
  ST r0,r0,#NQ_TMP+142
  ST r0,r0,#NQ_TMP+143
nq6k_dt_l:
  LD r4,r0,#NQ_TMP+142
  MOVI r5,256
  CMP r4,r5
  JMP[GE] @nq6k_dt_done
  LD r1,r0,#NQ_TMP+140
  LD r2,r0,#NQ_TMP+142
  CALL @nq6k_dequant
  ST r1,r0,#NQ_TMP+144
  LD r2,r0,#NQ_TMP+141
  LD r3,r0,#NQ_TMP+142
  ADD r2,r2,r3
  LD r2,r2,0
  LD r1,r0,#NQ_TMP+144
  FMUL r1,r1,r2
  LD r2,r0,#NQ_TMP+143
  FADD r2,r2,r1
  ST r2,r0,#NQ_TMP+143
  LD r4,r0,#NQ_TMP+142
  ADD r4,r4,r13
  ST r4,r0,#NQ_TMP+142
  JMP @nq6k_dt_l
nq6k_dt_done:
  LD r1,r0,#NQ_TMP+143
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; nq6k_gemv r1=byte address r2=rows r3=acts r4=out r5=stride bytes -> 0/-1
nq6k_gemv:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+150
  ST r2,r0,#NQ_TMP+151
  ST r3,r0,#NQ_TMP+152
  ST r4,r0,#NQ_TMP+153
  ST r5,r0,#NQ_TMP+154
  CMP r2,r0
  JMP[LE] @nq6k_g_bad
  ST r0,r0,#NQ_TMP+155
nq6k_g_l:
  LD r4,r0,#NQ_TMP+155
  LD r5,r0,#NQ_TMP+151
  CMP r4,r5
  JMP[GE] @nq6k_g_ok
  LD r1,r0,#NQ_TMP+150
  LD r2,r0,#NQ_TMP+154
  MUL r3,r4,r2
  ADD r1,r1,r3
  LD r2,r0,#NQ_TMP+152
  CALL @nq6k_dot256
  LD r3,r0,#NQ_TMP+153
  LD r4,r0,#NQ_TMP+155
  ADD r3,r3,r4
  ST r1,r3,0
  LD r4,r0,#NQ_TMP+155
  ADD r4,r4,r13
  ST r4,r0,#NQ_TMP+155
  JMP @nq6k_g_l
nq6k_g_ok:
  MOVI r1,0
  JMP @nq6k_g_out
nq6k_g_bad:
  LA r1,0xFFFFFFFF
nq6k_g_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=block r2=index -> r1=f32 dequant bits
nq8_dequant:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+16
  ST r2,r0,#NQ_TMP+17
  MOVI r3,32
  CMP r2,r3
  JMP[GE] @nq8_d_bad
  MOVI r4,0
  ST r4,r0,#NQ_TMP+18
  ; packed word = block[1 + (index >> 2)]
  SHR r6,r2,2
  ADDI r6,r6,1
  LD r7,r0,#NQ_TMP+16
  ADD r6,r7,r6
  LD r7,r6,0
  MOVI r8,3
  BOOL.8 r2,r2,r8
  ADD r1,r7,r0
  CALL @nq_byte
  MOVI r2,128
  CMP r1,r2
  JMP[LT] @nq8_d_pos
  ADDI r1,r1,-256
nq8_d_pos:
  CVTIF r1,r1
  LD r2,r0,#NQ_TMP+16
  LD r2,r2,0
  FMUL r1,r1,r2
  JMP @nq8_d_out
nq8_d_bad:
  LA r1,0x7FC00000
nq8_d_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=block r2=acts -> r1=f32 dot bits.  Unrolled 32-weight loop.
nq4_dot32:
  ST r15,r14,0
  LD r8,r1,0
  LD r4,r1,1
  LD r5,r1,2
  LD r6,r1,3
  LD r7,r1,4
  MOVI r9,0
  ADD r10,r2,r0
  ADD r2,r4,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,0
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r4,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,1
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r4,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,2
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r4,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,3
  FMUL r2,r2,r3
  FADD r9,r9,r2
  ADD r2,r5,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,4
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r5,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,5
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r5,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,6
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r5,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,7
  FMUL r2,r2,r3
  FADD r9,r9,r2
  ADD r2,r6,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,8
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r6,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,9
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r6,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,10
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r6,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,11
  FMUL r2,r2,r3
  FADD r9,r9,r2
  ADD r2,r7,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,12
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r7,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,13
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r7,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,14
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r7,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,15
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r4,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,16
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r4,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,17
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r4,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,18
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r4,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,19
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r5,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,20
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r5,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,21
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r5,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,22
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r5,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,23
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r6,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,24
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r6,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,25
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r6,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,26
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r6,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,27
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r7,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,28
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r7,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,29
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r7,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,30
  FMUL r2,r2,r3
  FADD r9,r9,r2
  SHR r2,r7,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADDI r2,r2,-8
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r10,31
  FMUL r2,r2,r3
  FADD r9,r9,r2
  ADD r1,r9,r0
  LD r15,r14,0
  RET
; r1=block r2=acts -> r1=f32 dot bits
nq8_dot32:
  ST r15,r14,0
  LD r8,r1,0
  MOVI r9,0
  ADD r10,r2,r0
  LD r3,r1,1
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s0
  ADDI r3,r3,-256
nq8s0:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,0
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,1
  SHR r3,r3,8
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s1
  ADDI r3,r3,-256
nq8s1:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,1
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,1
  SHR r3,r3,16
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s2
  ADDI r3,r3,-256
nq8s2:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,2
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,1
  SHR r3,r3,24
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s3
  ADDI r3,r3,-256
nq8s3:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,3
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,2
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s4
  ADDI r3,r3,-256
nq8s4:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,4
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,2
  SHR r3,r3,8
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s5
  ADDI r3,r3,-256
nq8s5:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,5
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,2
  SHR r3,r3,16
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s6
  ADDI r3,r3,-256
nq8s6:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,6
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,2
  SHR r3,r3,24
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s7
  ADDI r3,r3,-256
nq8s7:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,7
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,3
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s8
  ADDI r3,r3,-256
nq8s8:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,8
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,3
  SHR r3,r3,8
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s9
  ADDI r3,r3,-256
nq8s9:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,9
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,3
  SHR r3,r3,16
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s10
  ADDI r3,r3,-256
nq8s10:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,10
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,3
  SHR r3,r3,24
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s11
  ADDI r3,r3,-256
nq8s11:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,11
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,4
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s12
  ADDI r3,r3,-256
nq8s12:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,12
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,4
  SHR r3,r3,8
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s13
  ADDI r3,r3,-256
nq8s13:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,13
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,4
  SHR r3,r3,16
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s14
  ADDI r3,r3,-256
nq8s14:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,14
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,4
  SHR r3,r3,24
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s15
  ADDI r3,r3,-256
nq8s15:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,15
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,5
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s16
  ADDI r3,r3,-256
nq8s16:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,16
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,5
  SHR r3,r3,8
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s17
  ADDI r3,r3,-256
nq8s17:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,17
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,5
  SHR r3,r3,16
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s18
  ADDI r3,r3,-256
nq8s18:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,18
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,5
  SHR r3,r3,24
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s19
  ADDI r3,r3,-256
nq8s19:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,19
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,6
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s20
  ADDI r3,r3,-256
nq8s20:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,20
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,6
  SHR r3,r3,8
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s21
  ADDI r3,r3,-256
nq8s21:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,21
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,6
  SHR r3,r3,16
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s22
  ADDI r3,r3,-256
nq8s22:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,22
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,6
  SHR r3,r3,24
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s23
  ADDI r3,r3,-256
nq8s23:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,23
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,7
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s24
  ADDI r3,r3,-256
nq8s24:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,24
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,7
  SHR r3,r3,8
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s25
  ADDI r3,r3,-256
nq8s25:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,25
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,7
  SHR r3,r3,16
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s26
  ADDI r3,r3,-256
nq8s26:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,26
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,7
  SHR r3,r3,24
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s27
  ADDI r3,r3,-256
nq8s27:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,27
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,8
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s28
  ADDI r3,r3,-256
nq8s28:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,28
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,8
  SHR r3,r3,8
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s29
  ADDI r3,r3,-256
nq8s29:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,29
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,8
  SHR r3,r3,16
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s30
  ADDI r3,r3,-256
nq8s30:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,30
  FMUL r3,r3,r2
  FADD r9,r9,r3
  LD r3,r1,8
  SHR r3,r3,24
  MOVI r2,0xFF
  BOOL.8 r3,r3,r2
  MOVI r2,128
  CMP r3,r2
  JMP[LT] @nq8s31
  ADDI r3,r3,-256
nq8s31:
  CVTIF r3,r3
  FMUL r3,r3,r8
  LD r2,r10,31
  FMUL r3,r3,r2
  FADD r9,r9,r3
  ADD r1,r9,r0
  LD r15,r14,0
  RET
; ---------------------------------------------------------------------------
; nq_gemv_n r1=blocks r2=rows r3=blocks_per_row r4=acts r5=out
;           r6=block stride words r7=dot function -> 0/-1
; The dot function is r1=block r2=acts -> f32 bits.  This is the multi-block
; row path used by real model matrices (dim/32 or dim/256 blocks per row).
nq_gemv_n:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+160
  ST r2,r0,#NQ_TMP+161
  ST r3,r0,#NQ_TMP+162
  ST r4,r0,#NQ_TMP+163
  ST r5,r0,#NQ_TMP+164
  ST r6,r0,#NQ_TMP+165
  ST r7,r0,#NQ_TMP+166
  CMP r2,r0
  JMP[LE] @nqgn_fail
  CMP r3,r0
  JMP[LE] @nqgn_fail
  ST r0,r0,#NQ_TMP+167       ; row
nqgn_row:
  LD r4,r0,#NQ_TMP+167
  LD r5,r0,#NQ_TMP+161
  CMP r4,r5
  JMP[GE] @nqgn_ok
  ; blockptr = blocks + row*bpr*stride
  LD r1,r0,#NQ_TMP+162
  MUL r3,r4,r1
  LD r2,r0,#NQ_TMP+165
  MUL r3,r3,r2
  LD r1,r0,#NQ_TMP+160
  ADD r3,r1,r3
  ST r3,r0,#NQ_TMP+169
  LD r1,r0,#NQ_TMP+163
  ST r1,r0,#NQ_TMP+170       ; acts cursor
  ST r0,r0,#NQ_TMP+171       ; block index
  ST r0,r0,#NQ_TMP+168       ; acc
nqgn_blk:
  LD r4,r0,#NQ_TMP+171
  LD r5,r0,#NQ_TMP+162
  CMP r4,r5
  JMP[GE] @nqgn_rowdone
  LD r1,r0,#NQ_TMP+169
  LD r2,r0,#NQ_TMP+170
  LD r7,r0,#NQ_TMP+166
  CALLR r7
  LD r2,r0,#NQ_TMP+168
  FADD r2,r2,r1
  ST r2,r0,#NQ_TMP+168
  LD r1,r0,#NQ_TMP+169
  LD r2,r0,#NQ_TMP+165
  ADD r1,r1,r2
  ST r1,r0,#NQ_TMP+169
  LD r1,r0,#NQ_TMP+170
  MOVI r2,32
  ADD r1,r1,r2
  ST r1,r0,#NQ_TMP+170
  LD r4,r0,#NQ_TMP+171
  ADD r4,r4,r13
  ST r4,r0,#NQ_TMP+171
  JMP @nqgn_blk
nqgn_rowdone:
  LD r1,r0,#NQ_TMP+164
  LD r2,r0,#NQ_TMP+167
  ADD r1,r1,r2
  LD r3,r0,#NQ_TMP+168
  ST r3,r1,0
  LD r1,r0,#NQ_TMP+167
  ADD r1,r1,r13
  ST r1,r0,#NQ_TMP+167
  JMP @nqgn_row
nqgn_ok:
  MOVI r1,0
  JMP @nqgn_out
nqgn_fail:
  LA r1,0xFFFFFFFF
nqgn_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; Multi-block wrappers.  r1=blocks r2=rows r3=bpr r4=acts r5=out.
nq4_gemv_n:
  MOVI r6,5
  LA r7,@nq4_dot32
  JMP @nq_gemv_n
nq4_1_gemv_n:
  MOVI r6,6
  LA r7,@nq4_1_dot32
  JMP @nq_gemv_n
nq5_0_gemv_n:
  MOVI r6,6
  LA r7,@nq5_0_dot32
  JMP @nq_gemv_n
nq5_1_gemv_n:
  MOVI r6,7
  LA r7,@nq5_1_dot32
  JMP @nq_gemv_n
nq8_gemv_n:
  MOVI r6,9
  LA r7,@nq8_dot32
  JMP @nq_gemv_n
nq4k_gemv_n:
  MOVI r6,36
  LA r7,@nq4k_dot256
  JMP @nq_gemv_n
nq6k_dot256_w:
  SHL r1,r1,2
  JMP @nq6k_dot256
nq6k_gemv_n:
  MOVI r6,53
  LA r7,@nq6k_dot256_w
  JMP @nq_gemv_n

; r1=blocks r2=nblocks r3=acts r4=out -> 0/-1
nq4_gemv:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+24
  ST r2,r0,#NQ_TMP+25
  ST r3,r0,#NQ_TMP+26
  ST r4,r0,#NQ_TMP+27
  CMP r2,r0
  JMP[EQ] @nq4_g_fail
  MOVI r1,0
  ST r1,r0,#NQ_TMP+28
nq4_g_l:
  LD r1,r0,#NQ_TMP+28
  LD r2,r0,#NQ_TMP+25
  CMP r1,r2
  JMP[GE] @nq4_g_ok
  LD r1,r0,#NQ_TMP+24
  LD r2,r0,#NQ_TMP+26
  CALL @nq4_dot32
  LD r2,r0,#NQ_TMP+27
  LD r3,r0,#NQ_TMP+28
  ADD r2,r2,r3
  ST r1,r2,0
  LD r1,r0,#NQ_TMP+24
  ADDI r1,r1,5
  ST r1,r0,#NQ_TMP+24
  LD r1,r0,#NQ_TMP+28
  ADD r1,r1,r13
  ST r1,r0,#NQ_TMP+28
  JMP @nq4_g_l
nq4_g_ok:
  MOVI r1,0
  JMP @nq4_g_out
nq4_g_fail:
  LA r1,0xFFFFFFFF
nq4_g_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=blocks r2=nblocks r3=acts r4=out -> 0/-1
nq8_gemv:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+24
  ST r2,r0,#NQ_TMP+25
  ST r3,r0,#NQ_TMP+26
  ST r4,r0,#NQ_TMP+27
  CMP r2,r0
  JMP[EQ] @nq8_g_fail
  MOVI r1,0
  ST r1,r0,#NQ_TMP+28
nq8_g_l:
  LD r1,r0,#NQ_TMP+28
  LD r2,r0,#NQ_TMP+25
  CMP r1,r2
  JMP[GE] @nq8_g_ok
  LD r1,r0,#NQ_TMP+24
  LD r2,r0,#NQ_TMP+26
  CALL @nq8_dot32
  LD r2,r0,#NQ_TMP+27
  LD r3,r0,#NQ_TMP+28
  ADD r2,r2,r3
  ST r1,r2,0
  LD r1,r0,#NQ_TMP+24
  ADDI r1,r1,9
  ST r1,r0,#NQ_TMP+24
  LD r1,r0,#NQ_TMP+28
  ADD r1,r1,r13
  ST r1,r0,#NQ_TMP+28
  JMP @nq8_g_l
nq8_g_ok:
  MOVI r1,0
  JMP @nq8_g_out
nq8_g_fail:
  LA r1,0xFFFFFFFF
nq8_g_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; Q5_0 / Q5_1 blocks (GGUF-compatible packed 5-bit weights, f32 scale).
;
; Q5_0 block (6 words):
;   word 0  f32 scale d
;   word 1  32 high bits, bit i = high bit of weight i
;   words 2..5  16 packed bytes; byte j low nibble = q[j], high = q[16+j]
;   dequant(i) = d * ((low4 | (highbit<<4)) - 16)
;
; Q5_1 block (7 words):
;   word 0  f32 scale d
;   word 1  f32 min m
;   word 2  32 high bits
;   words 3..6  16 packed bytes
;   dequant(i) = d * (low4 | (highbit<<4)) + m
;
; The GGUF source blocks are 22/24 bytes (f16 d[/m], qh, qs); ngguf_blocks_to_nq4
; widens the scales to f32 and preserves qh/qs.

; r1=block r2=index -> r1=high bit (0/1).  Q5_0 has qh at +1,
; Q5_1 at +2 (the min occupies +1).
nq5_high0:
  LD r3,r1,1
  JMP @nq5_high_body
nq5_high1:
  LD r3,r1,2
nq5_high_body:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+30
  ST r2,r0,#NQ_TMP+31
  LD r4,r0,#NQ_TMP+31
nq5_h8:
  MOVI r5,8
  CMP r4,r5
  JMP[LT] @nq5_hb
  SHR r3,r3,8
  SUB r4,r4,r5
  JMP @nq5_h8
nq5_hb:
  CMP r4,r0
  JMP[EQ] @nq5_hm
  SHR r3,r3,1
  SUB r4,r4,r13
  JMP @nq5_hb
nq5_hm:
  MOVI r2,1
  BOOL.8 r1,r3,r2
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=block r2=index -> r1=low nibble (0..15).  Q5_0 qs starts at +2,
; Q5_1 at +3 (d, m, qh precede it).
nq5_nibble0:
  MOVI r3,2
  JMP @nq5_nibble_body
nq5_nibble1:
  MOVI r3,3
nq5_nibble_body:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+32
  ST r2,r0,#NQ_TMP+33
  ST r3,r0,#NQ_TMP+34
  MOVI r3,15
  BOOL.8 r4,r2,r3
  SHR r6,r4,2
  LD r5,r0,#NQ_TMP+34
  ADD r6,r6,r5
  ADD r6,r1,r6
  LD r7,r6,0
  MOVI r8,3
  BOOL.8 r2,r4,r8
  ADD r1,r7,r0
  CALL @nq_byte
  LD r2,r0,#NQ_TMP+33
  MOVI r3,16
  CMP r2,r3
  JMP[LT] @nq5_nib_low
  SHR r1,r1,4
nq5_nib_low:
  MOVI r2,15
  BOOL.8 r1,r1,r2
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=block r2=index -> r1=f32 dequant bits
nq5_0_dequant:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+16
  ST r2,r0,#NQ_TMP+17
  MOVI r3,32
  CMP r2,r3
  JMP[GE] @nq5_0_bad
  CALL @nq5_nibble0
  ST r1,r0,#NQ_TMP+18
  LD r1,r0,#NQ_TMP+16
  LD r2,r0,#NQ_TMP+17
  CALL @nq5_high0
  SHL r1,r1,4
  LD r2,r0,#NQ_TMP+18
  ADD r1,r1,r2
  ADDI r1,r1,-16
  CVTIF r1,r1
  LD r2,r0,#NQ_TMP+16
  LD r2,r2,0
  FMUL r1,r1,r2
  JMP @nq5_0_out
nq5_0_bad:
  LA r1,0x7FC00000
nq5_0_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=block r2=index -> r1=f32 dequant bits
nq5_1_dequant:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+16
  ST r2,r0,#NQ_TMP+17
  MOVI r3,32
  CMP r2,r3
  JMP[GE] @nq5_1_bad
  CALL @nq5_nibble1
  ST r1,r0,#NQ_TMP+18
  LD r1,r0,#NQ_TMP+16
  LD r2,r0,#NQ_TMP+17
  CALL @nq5_high1
  SHL r1,r1,4
  LD r2,r0,#NQ_TMP+18
  ADD r1,r1,r2
  CVTIF r1,r1
  LD r2,r0,#NQ_TMP+16
  LD r3,r2,0
  FMUL r1,r1,r3
  LD r3,r2,1
  FADD r1,r1,r3
  JMP @nq5_1_out
nq5_1_bad:
  LA r1,0x7FC00000
nq5_1_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=block r2=acts -> r1=f32 dot bits
nq5_0_dot32:
  ST r15,r14,0
  LD r8,r1,0
  LD r12,r1,1
  LD r4,r1,2
  LD r5,r1,3
  LD r6,r1,4
  LD r7,r1,5
  MOVI r10,0
  ADD r11,r2,r0
  ADD r2,r4,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADD r3,r12,r0
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,0
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,1
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,1
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,2
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,2
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,3
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,3
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r2,r5,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,4
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,4
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,5
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,5
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,6
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,6
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,7
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,7
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r2,r6,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,8
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,8
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,9
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,9
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,10
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,10
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,11
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,11
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r2,r7,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,12
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,12
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,13
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,13
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,14
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,14
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,15
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,15
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,16
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,16
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,17
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,17
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,18
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,18
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,19
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,19
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,20
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,20
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,21
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,21
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,22
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,22
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,23
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,23
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,24
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,24
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,25
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,25
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,26
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,26
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,27
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,27
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,28
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,28
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,29
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,29
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,30
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,30
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,31
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  ADDI r2,r2,-16
  CVTIF r2,r2
  FMUL r2,r2,r8
  LD r3,r11,31
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r1,r10,r0
  LD r15,r14,0
  RET
; r1=block r2=acts -> r1=f32 dot bits
nq5_1_dot32:
  ST r15,r14,0
  LD r8,r1,0
  LD r9,r1,1
  LD r12,r1,2
  LD r4,r1,3
  LD r5,r1,4
  LD r6,r1,5
  LD r7,r1,6
  MOVI r10,0
  ADD r11,r2,r0
  ADD r2,r4,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  ADD r3,r12,r0
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,0
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,1
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,1
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,2
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,2
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,3
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,3
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r2,r5,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,4
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,4
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,5
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,5
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,6
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,6
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,7
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,7
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r2,r6,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,8
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,8
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,9
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,9
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,10
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,10
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,11
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,11
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r2,r7,r0
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,12
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,12
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,8
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,13
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,13
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,16
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,14
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,14
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,24
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,15
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,15
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,16
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,16
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,17
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,17
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,18
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,18
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r4,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,19
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,19
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,20
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,20
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,21
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,21
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,22
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,22
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r5,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,23
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,23
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,24
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,24
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,25
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,25
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,26
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,26
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r6,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,27
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,27
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,4
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,28
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,28
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,12
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,29
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,29
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,20
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,30
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,30
  FMUL r2,r2,r3
  FADD r10,r10,r2
  SHR r2,r7,28
  MOVI r3,0xF
  BOOL.8 r2,r2,r3
  SHR r3,r12,31
  BOOL.8 r3,r3,r13
  SHL r3,r3,4
  BOOL.14 r2,r2,r3
  CVTIF r2,r2
  FMUL r2,r2,r8
  FADD r2,r2,r9
  LD r3,r11,31
  FMUL r2,r2,r3
  FADD r10,r10,r2
  ADD r1,r10,r0
  LD r15,r14,0
  RET
; r1=blocks r2=nblocks r3=acts r4=out -> 0/-1
nq5_0_gemv:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+24
  ST r2,r0,#NQ_TMP+25
  ST r3,r0,#NQ_TMP+26
  ST r4,r0,#NQ_TMP+27
  CMP r2,r0
  JMP[EQ] @nq5_0_g_fail
  MOVI r1,0
  ST r1,r0,#NQ_TMP+28
nq5_0_g_l:
  LD r1,r0,#NQ_TMP+28
  LD r2,r0,#NQ_TMP+25
  CMP r1,r2
  JMP[GE] @nq5_0_g_ok
  LD r1,r0,#NQ_TMP+24
  LD r2,r0,#NQ_TMP+26
  CALL @nq5_0_dot32
  LD r2,r0,#NQ_TMP+27
  LD r3,r0,#NQ_TMP+28
  ADD r2,r2,r3
  ST r1,r2,0
  LD r1,r0,#NQ_TMP+24
  ADDI r1,r1,6
  ST r1,r0,#NQ_TMP+24
  LD r1,r0,#NQ_TMP+28
  ADD r1,r1,r13
  ST r1,r0,#NQ_TMP+28
  JMP @nq5_0_g_l
nq5_0_g_ok:
  MOVI r1,0
  JMP @nq5_0_g_out
nq5_0_g_fail:
  LA r1,0xFFFFFFFF
nq5_0_g_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=blocks r2=nblocks r3=acts r4=out -> 0/-1
nq5_1_gemv:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQ_TMP+24
  ST r2,r0,#NQ_TMP+25
  ST r3,r0,#NQ_TMP+26
  ST r4,r0,#NQ_TMP+27
  CMP r2,r0
  JMP[EQ] @nq5_1_g_fail
  MOVI r1,0
  ST r1,r0,#NQ_TMP+28
nq5_1_g_l:
  LD r1,r0,#NQ_TMP+28
  LD r2,r0,#NQ_TMP+25
  CMP r1,r2
  JMP[GE] @nq5_1_g_ok
  LD r1,r0,#NQ_TMP+24
  LD r2,r0,#NQ_TMP+26
  CALL @nq5_1_dot32
  LD r2,r0,#NQ_TMP+27
  LD r3,r0,#NQ_TMP+28
  ADD r2,r2,r3
  ST r1,r2,0
  LD r1,r0,#NQ_TMP+24
  ADDI r1,r1,7
  ST r1,r0,#NQ_TMP+24
  LD r1,r0,#NQ_TMP+28
  ADD r1,r1,r13
  ST r1,r0,#NQ_TMP+28
  JMP @nq5_1_g_l
nq5_1_g_ok:
  MOVI r1,0
  JMP @nq5_1_g_out
nq5_1_g_fail:
  LA r1,0xFFFFFFFF
nq5_1_g_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

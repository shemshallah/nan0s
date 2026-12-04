; nq4k_test.nas - exact Q4_K 256-weight super-block dequantization.
;
; One synthetic llama.cpp-layout Q4_K block (36 words / 144 bytes):
;   d = f16 1.0, dmin = f16 0.5
;   scale[0..7] = 1..8, min[0..7] = 0..7 (packed 6-bit)
;   qs[i] = (i*0x1D + 0x23) & 0xFF
; Selected indices cover all eight sub-blocks, both 6-bit packing paths,
; both nibble halves and the 256-boundary NaN case.  The expected bits are
; the scalar reference y = f16(d)*s*q - f16(dmin)*m.
; Prints O on success, F on failure.

.org 0
JMP @main

.org 0x9000
block:
  .word 0x38003C00,0x04030201,0x03020100,0x78675645,0x7A5D4023,0xEED1B497
  .word 0x6245280B,0xD6B99C7F,0x4A2D10F3,0xBEA18467,0x3215F8DB,0xA6896C4F
  .word 0x1AFDE0C3,0x8E715437,0x02E5C8AB,0x76593C1F,0xEACDB093,0x5E412407
  .word 0xD2B5987B,0x46290CEF,0xBA9D8063,0x2E11F4D7,0xA285684B,0x16F9DCBF
  .word 0x8A6D5033,0xFEE1C4A7,0x7255381B,0xE6C9AC8F,0x5A3D2003,0xCEB19477
  .word 0x422508EB,0xB6997C5F,0x2A0DF0D3,0x9E816447,0x12F5D8BB,0x86694C2F

.org 0x10000
main:
  MOVI r0,0
  MOVI r13,1
  MOVI r14,0x7000
  LA r1,0x40400000
  MOVI r2,0
  CALL @check
  LA r1,0x00000000
  MOVI r2,1
  CALL @check
  LA r1,0x40C00000
  MOVI r2,31
  CALL @check
  LA r1,0x40600000
  MOVI r2,32
  CALL @check
  LA r1,0x40F00000
  MOVI r2,33
  CALL @check
  LA r1,0x419C0000
  MOVI r2,63
  CALL @check
  LA r1,0x41000000
  MOVI r2,64
  CALL @check
  LA r1,0xBF800000
  MOVI r2,65
  CALL @check
  LA r1,0x41880000
  MOVI r2,95
  CALL @check
  LA r1,0x423A0000
  MOVI r2,96
  CALL @check
  LA r1,0x41680000
  MOVI r2,127
  CALL @check
  LA r1,0x41500000
  MOVI r2,128
  CALL @check
  LA r1,0x41E00000
  MOVI r2,159
  CALL @check
  LA r1,0x41900000
  MOVI r2,192
  CALL @check
  LA r1,0x421C0000
  MOVI r2,223
  CALL @check
  LA r1,0x42720000
  MOVI r2,255
  CALL @check
  LA r1,0x7FC00000
  MOVI r2,256
  CALL @check

  MOVI r1,79
  PUTC r1
  HALT

; r1=expected f32 bits r2=index
check:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,0x9500
  ST r2,r0,0x9501
  LA r1,@block
  LD r2,r0,0x9501
  CALL @nq4k_dequant
  LD r2,r0,0x9500
  CMP r1,r2
  JMP[NE] @fail
  SUB r14,r14,r13
  LD r15,r14,0
  RET

fail:
  MOVI r1,70
  PUTC r1
  HALT

.include "../lib/nq4.nas"

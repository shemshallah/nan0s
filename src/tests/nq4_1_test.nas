; nq4_1_test.nas - exact expanded Q4_1 dequantization.
;
; Block: f32 d = 2.0, f32 m = -1.0, payload bytes chosen so that low nibbles
; are 0..15 and high nibbles are 15..0.  y = d*q + m, q unsigned 0..15.
; Selected indices cover low/high nibbles and the 32-boundary NaN.
; Prints O on success, F on failure.

.org 0
JMP @main

.org 0x9000
block:
  .word 0x40000000,0xBF800000,0xC3D2E1F0,0x8796A5B4,0x4B5A6978,0x0F1E2D3C

.org 0x10000
main:
  MOVI r0,0
  MOVI r13,1
  MOVI r14,0x7000
  LA r1,0xBF800000
  MOVI r2,0
  CALL @check
  LA r1,0x3F800000
  MOVI r2,1
  CALL @check
  LA r1,0x41E80000
  MOVI r2,15
  CALL @check
  LA r1,0x41E80000
  MOVI r2,16
  CALL @check
  LA r1,0x41D80000
  MOVI r2,17
  CALL @check
  LA r1,0xBF800000
  MOVI r2,31
  CALL @check
  LA r1,0x7FC00000
  MOVI r2,32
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
  CALL @nq4_1_dequant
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

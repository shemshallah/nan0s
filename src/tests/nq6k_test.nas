; nq6k_test.nas - exact Q6_K dequantization (210-byte byte-addressed block).
;
; ql[i]=(i*0x1D+0x23)&0xFF, qh[i]=(i*7+0x11)&0xFF, scales=1..16, d=1.0.
; Selected indices cover both 128-weight groups, all four parts, both halves
; and the 256-boundary NaN.  Prints O on success, F on failure.

.org 0
JMP @main

.org 0x9000
block:
  .word 0x7A5D4023,0xEED1B497,0x6245280B,0xD6B99C7F,0x4A2D10F3,0xBEA18467
  .word 0x3215F8DB,0xA6896C4F,0x1AFDE0C3,0x8E715437,0x02E5C8AB,0x76593C1F
  .word 0xEACDB093,0x5E412407,0xD2B5987B,0x46290CEF,0xBA9D8063,0x2E11F4D7
  .word 0xA285684B,0x16F9DCBF,0x8A6D5033,0xFEE1C4A7,0x7255381B,0xE6C9AC8F
  .word 0x5A3D2003,0xCEB19477,0x422508EB,0xB6997C5F,0x2A0DF0D3,0x9E816447
  .word 0x12F5D8BB,0x86694C2F,0x261F1811,0x423B342D,0x5E575049,0x7A736C65
  .word 0x968F8881,0xB2ABA49D,0xCEC7C0B9,0xEAE3DCD5,0x06FFF8F1,0x221B140D
  .word 0x3E373029,0x5A534C45,0x766F6861,0x928B847D,0xAEA7A099,0xCAC3BCB5
  .word 0x04030201,0x08070605,0x0C0B0A09,0x100F0E0D,0x00003C00

.org 0x10000
.include "../lib/nq4.nas"

main:
  MOVI r0,0
  MOVI r13,1
  MOVI r14,0x7000
  LA r1,0xC1500000
  MOVI r2,0
  CALL @check
  LA r1,0xC2000000
  MOVI r2,1
  CALL @check
  LA r1,0x40C00000
  MOVI r2,15
  CALL @check
  LA r1,0xC1D00000
  MOVI r2,16
  CALL @check
  LA r1,0x41400000
  MOVI r2,31
  CALL @check
  LA r1,0xC2AE0000
  MOVI r2,32
  CALL @check
  LA r1,0x00000000
  MOVI r2,33
  CALL @check
  LA r1,0x41900000
  MOVI r2,47
  CALL @check
  LA r1,0x41C00000
  MOVI r2,63
  CALL @check
  LA r1,0xC28C0000
  MOVI r2,64
  CALL @check
  LA r1,0x42700000
  MOVI r2,95
  CALL @check
  LA r1,0xC30C0000
  MOVI r2,96
  CALL @check
  LA r1,0x43200000
  MOVI r2,127
  CALL @check
  LA r1,0xC2EA0000
  MOVI r2,128
  CALL @check
  LA r1,0x42700000
  MOVI r2,159
  CALL @check
  LA r1,0x438F0000
  MOVI r2,192
  CALL @check
  LA r1,0x43C00000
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
  SHL r1,r1,2
  LD r2,r0,0x9501
  CALL @nq6k_dequant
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

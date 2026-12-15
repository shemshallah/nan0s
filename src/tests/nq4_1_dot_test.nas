; nq4_1_dot_test.nas - expanded Q4_1 dot and 2-row GEMV.
;
; Block: d=2.0, m=-1.0, low nibbles 0..15, high nibbles 15..0.
; q values: 0..15 then 15..0; y = 2*q - 1.
; all-ones acts -> 448.0; first-half acts -> 224.0; 2-row GEMV -> 448/448.
; Prints O on success, F on failure.

.org 0
JMP @main

.org 0x9000
block:
  .word 0x40000000,0xBF800000,0xC3D2E1F0,0x8796A5B4,0x4B5A6978,0x0F1E2D3C
block2:
  .word 0x40000000,0xBF800000,0xC3D2E1F0,0x8796A5B4,0x4B5A6978,0x0F1E2D3C
ones:
  .word 0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000
  .word 0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000
  .word 0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000
  .word 0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000
half:
  .word 0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000
  .word 0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000
  .word 0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0
out:
  .word 0,0

.org 0x10000
main:
  MOVI r0,0
  MOVI r13,1
  MOVI r14,0x7000

  LA r1,@block
  LA r2,@ones
  CALL @nq4_1_dot32
  LA r2,0x43E00000
  CMP r1,r2
  JMP[NE] @fail

  LA r1,@block
  LA r2,@half
  CALL @nq4_1_dot32
  LA r2,0x43600000
  CMP r1,r2
  JMP[NE] @fail

  LA r1,@block
  MOVI r2,2
  LA r3,@ones
  LA r4,@out
  CALL @nq4_1_gemv
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@out
  LD r2,r1,0
  LA r3,0x43E00000
  CMP r2,r3
  JMP[NE] @fail
  LD r2,r1,1
  CMP r2,r3
  JMP[NE] @fail

  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

.include "../lib/nq4.nas"

; ots_verify_run.nas - dynamic NaN Winternitz-4 verifier CLI.
;
; Input: 64 hex chars root at byte 0x400000, 64 hex chars pub at 0x400040,
;        4288 hex chars signature at 0x400080.
; Prints P if the signature verifies the root, F otherwise.
.org 0
JMP @main
.org 0x1000
.include "../lib/sha256.nas"
.include "../lib/ots.nas"
.include "../lib/hex.nas"
main:
  MOVI r0,0
  MOVI r13,1
  LA r14,0x300000
  ; packed hex -> one char per word at 0x700000 (4416 chars)
  MOVI r10,0
conv:
  MOVI r11,4416
  CMP r10,r11
  JMP[GE] @conv_d
  LA r8,0x400000
  ADD r8,r8,r10
  LDB r1,r8,0
  LA r9,0x700000
  ADD r9,r9,r10
  ST r1,r9,0
  ADD r10,r10,r13
  JMP @conv
conv_d:
  LA r1,0x700000
  MOVI r2,64
  LA r3,0x80000
  CALL @hex_parse
  MOVI r11,32
  CMP r1,r11
  JMP[NE] @fail
  LA r1,0x700040
  MOVI r2,64
  LA r3,0x80020
  CALL @hex_parse
  MOVI r11,32
  CMP r1,r11
  JMP[NE] @fail
  LA r1,0x700080
  MOVI r2,4288
  LA r3,0x90000
  CALL @hex_parse
  MOVI r11,2144
  CMP r1,r11
  JMP[NE] @fail
  LA r1,0x80000
  LA r2,0x90000
  LA r3,0x80020
  LA r4,0x82000
  CALL @ots_verify_bin
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,80
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

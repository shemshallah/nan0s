; ots_cli_run.nas - dynamic NaN Winternitz-4 signer CLI.
;
; Input: 64 hex chars of master seed at byte 0x400000, 64 hex chars of the
;        32-byte manifest root at byte 0x400040.
; Output: sig.hex at 0xA0000 (4288 chars), pub.hex at 0xA2000 (64),
;        kid.hex at 0xA2100 (32), anchor.hex at 0xA4000 (1024).
;        Prints P on success.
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
  ; packed hex bytes at 0x400000 -> one char per word at 0x700000
  MOVI r10,0
hexconv:
  MOVI r11,128
  CMP r10,r11
  JMP[GE] @hexconv_d
  LA r8,0x400000
  ADD r8,r8,r10
  LDB r1,r8,0
  LA r9,0x700000
  ADD r9,r9,r10
  ST r1,r9,0
  ADD r10,r10,r13
  JMP @hexconv
hexconv_d:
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
  LA r1,0x80000
  LA r2,0x80020
  LA r3,0x90000
  LA r4,0x91000
  LA r5,0x91040
  LA r6,0x82000
  CALL @ots_sign_bin
  ; sig / pub / kid hex
  LA r1,0x90000
  MOVI r2,2144
  LA r3,0xA0000
  CALL @hex_emit
  LA r1,0x91000
  MOVI r2,32
  LA r3,0xA2000
  CALL @hex_emit
  LA r1,0x91040
  MOVI r2,16
  LA r3,0xA2100
  CALL @hex_emit
  ; anchor words: "OTSA0001" | kid | pub | zeros
  LA r8,0xA3000
  LA r9,@magic
  MOVI r10,0
mag_l:
  MOVI r11,8
  CMP r10,r11
  JMP[GE] @kid_l0
  ADD r11,r9,r10
  LD r1,r11,0
  ADD r11,r8,r10
  ST r1,r11,0
  ADD r10,r10,r13
  JMP @mag_l
kid_l0:
  MOVI r10,0
kid_l:
  MOVI r11,16
  CMP r10,r11
  JMP[GE] @pub_l0
  LA r9,0x91040
  ADD r9,r9,r10
  LD r1,r9,0
  MOVI r11,8
  ADD r11,r11,r10
  ADD r11,r8,r11
  ST r1,r11,0
  ADD r10,r10,r13
  JMP @kid_l
pub_l0:
  MOVI r10,0
pub_l:
  MOVI r11,32
  CMP r10,r11
  JMP[GE] @zero_l0
  LA r9,0x91000
  ADD r9,r9,r10
  LD r1,r9,0
  MOVI r11,24
  ADD r11,r11,r10
  ADD r11,r8,r11
  ST r1,r11,0
  ADD r10,r10,r13
  JMP @pub_l
zero_l0:
  MOVI r10,56
zero_l:
  MOVI r11,512
  CMP r10,r11
  JMP[GE] @anchor_hex
  ADD r11,r8,r10
  ST r0,r11,0
  ADD r10,r10,r13
  JMP @zero_l
anchor_hex:
  LA r1,0xA3000
  MOVI r2,512
  LA r3,0xA4000
  CALL @hex_emit
  ; pack one-char-per-word hex into byte streams for the host dumps
  LA r1,0xA0000
  MOVI r2,4288
  LA r3,0xB0000
  CALL @pack_words
  LA r1,0xA2000
  MOVI r2,64
  LA r3,0xB2000
  CALL @pack_words
  LA r1,0xA2100
  MOVI r2,32
  LA r3,0xB2100
  CALL @pack_words
  LA r1,0xA4000
  MOVI r2,1024
  LA r3,0xB4000
  CALL @pack_words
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
; r1=word chars, r2=count, r3=byte dst
pack_words:
  MOVI r4,0
pw_l:
  CMP r4,r2
  JMP[GE] @pw_d
  ADD r5,r1,r4
  LD r6,r5,0
  ADD r5,r3,r4
  STB r6,r5,0
  ADD r4,r4,r13
  JMP @pw_l
pw_d:
  RET
magic:
 .word 79,84,83,65,48,48,48,49

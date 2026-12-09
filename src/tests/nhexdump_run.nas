; nhexdump_run.nas - NaN-native binary -> hex/offset text (mkbase format).
;
; Input: bytes at 0x400000; length LE32 at 0x20000.
; Output: text at 0x1000000, length LE32 at 0x20010.  Layout is
;   ; header
;   xx xx ... xx   ; +0000
; with up to 16 bytes per row and a final newline, matching the retired
; gawk/xxd path byte for byte.
.org 0
JMP @main
.org 0x1000
main:
  MOVI r0,0
  MOVI r13,1
  ; length
  LA r4,0x20000
  LDB r5,r4,0
  LDB r6,r4,1
  SHL r6,r6,8
  ADD r5,r5,r6
  LDB r6,r4,2
  SHL r6,r6,16
  ADD r5,r5,r6
  LDB r6,r4,3
  SHL r6,r6,24
  ADD r5,r5,r6

  LA r9,0x1000000
  MOVI r10,0

  ; header
  LA r6,@hdr
  MOVI r7,0
hdr_l:
  LA r8,#HDRLEN
  CMP r7,r8
  JMP[GE] @hdr_d
  ADD r8,r6,r7
  LD r1,r8,0
  CALL @putc
  ADD r7,r7,r13
  JMP @hdr_l
hdr_d:
  MOVI r1,10
  CALL @putc

  ; rows
  MOVI r4,0
row_l:
  CMP r4,r5
  JMP[GE] @done
  MOVI r6,0
  ADD r8,r5,r0
  SUB r8,r8,r4
  MOVI r7,16
  CMP r8,r7
  JMP[LE] @row_n
  ADD r8,r7,r0
row_n:
  ; r8 = bytes in this row; r6 = column
col_l:
  CMP r6,r8
  JMP[GE] @row_tail
  CMP r6,r0
  JMP[EQ] @col_byte
  MOVI r1,32
  CALL @putc
col_byte:
  LA r1,0x400000
  ADD r1,r1,r4
  ADD r1,r1,r6
  LDB r2,r1,0
  ADD r11,r2,r0
  ; high nibble
  ADD r1,r2,r0
  SHR r1,r1,4
  MOVI r3,15
  BOOL.8 r1,r1,r3
  CALL @hexd
  ; low nibble
  MOVI r3,15
  BOOL.8 r2,r11,r3
  ADD r1,r2,r0
  CALL @hexd
  ADD r6,r6,r13
  JMP @col_l
row_tail:
  MOVI r1,32
  CALL @putc
  MOVI r1,32
  CALL @putc
  MOVI r1,32
  CALL @putc
  MOVI r1,59
  CALL @putc
  MOVI r1,32
  CALL @putc
  MOVI r1,43
  CALL @putc
  ; 4 offset hex digits
  ADD r1,r4,r0
  SHR r1,r1,12
  MOVI r3,15
  BOOL.8 r1,r1,r3
  CALL @hexd
  ADD r1,r4,r0
  SHR r1,r1,8
  MOVI r3,15
  BOOL.8 r1,r1,r3
  CALL @hexd
  ADD r1,r4,r0
  SHR r1,r1,4
  MOVI r3,15
  BOOL.8 r1,r1,r3
  CALL @hexd
  ADD r1,r4,r0
  MOVI r3,15
  BOOL.8 r1,r1,r3
  CALL @hexd
  MOVI r1,10
  CALL @putc
  MOVI r6,16
  ADD r4,r4,r6
  JMP @row_l
done:
  LA r4,0x20010
  ADD r1,r10,r0
  STB r1,r4,0
  SHR r1,r1,8
  STB r1,r4,1
  SHR r1,r1,8
  STB r1,r4,2
  SHR r1,r1,8
  STB r1,r4,3
  MOVI r1,80
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

; r1=char, appends to r9 at r10; clobbers r12
putc:
  ADD r12,r9,r10
  STB r1,r12,0
  ADD r10,r10,r13
  RET

; r1=0..15 -> emit one lowercase hex digit; clobbers r2,r3
hexd:
  MOVI r2,10
  CMP r1,r2
  JMP[LT] @hex_num
  MOVI r2,97
  ADD r1,r1,r2
  MOVI r2,10
  SUB r1,r1,r2
  JMP @hex_out
hex_num:
  MOVI r2,48
  ADD r1,r1,r2
hex_out:
  JMP @putc

.equ HDRLEN 102
hdr:
 .word 59,32,78,97,78,86,77,48,32,110,97,116,105,118,101,32
 .word 98,111,117,110,100,97,114,121,32,40,78,97,78,49,54,32
 .word 43,32,68,73,83,80,81,47,68,73,83,80,83,69,84,41
 .word 59,32,98,121,116,101,115,32,102,114,111,109,32,116,111,111
 .word 108,115,47,115,99,97,102,102,111,108,100,47,110,97,110,118
 .word 109,48,46,115,44,32,111,98,106,100,117,109,112,45,118,101
 .word 114,105,102,105,101,100

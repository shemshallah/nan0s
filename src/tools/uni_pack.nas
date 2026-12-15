; uni_pack.nas - NaN-native NANUNI1 universal image packer.
;
; One staging file is loaded as 8-byte guest words at 0x400000:
;   +0x000000  i386 signed boot window (129 sectors)
;   +0x040000  x86-64 signed boot window (129 sectors)
;   +0x080000  A64 core blob
;   +0x0C0000  stage-1 boot manager raw words (shared by every adapter)
;   +0x100000  NANUNI1 header sector template
;   +0x140000  shared guest payload raw words
;   +0x180000  five size words (two pad bytes, LE32 payload, two pad bytes):
;              i386 bytes, x64 bytes, A64 bytes, stage1 bytes, payload bytes
;
; Output is 2097152 guest words (16 MiB raw) at 0x600000:
;   LBA 0    i386 window
;   LBA 129  stage-1 boot manager
;   LBA 240  NANUNI1 header (guest_lba=640, guest_bytes=payload bytes)
;   LBA 256  x86-64 window
;   LBA 512  A64 core
;   LBA 640  shared guest payload
.org 0
JMP @main
.equ OUTW    0x600000
.equ IN_I386 0x400000
.equ IN_X64  0x440000
.equ IN_A64  0x480000
.equ IN_BOOT 0x4C0000
.equ IN_HDR  0x500000
.equ IN_PAY  0x540000
.equ IN_SIZ  0x580000
.equ HDRW    0x603C00
.equ PAYW    0x60A000

main:
  MOVI r13,1
  LA r11,#IN_SIZ
  ; zero the 16 MiB output
  LA r1,#OUTW
  MOVI r2,0
  LA r3,0x200000
  BFILL r1,r2,r3
  ; i386 window
  LA r1,#OUTW
  LA r2,#IN_I386
  LA r3,8256
  BCOPY r1,r2,r3
  ; stage-1 boot manager at LBA 129
  LA r1,0x602040
  LA r2,#IN_BOOT
  LD r3,r11,3
  ADDI r3,r3,7
  SHR r3,r3,3
  BCOPY r1,r2,r3
  ; x86-64 window
  LA r1,0x604000
  LA r2,#IN_X64
  LA r3,8256
  BCOPY r1,r2,r3
  ; A64 core
  LA r1,0x608000
  LA r2,#IN_A64
  LD r3,r11,2
  ADDI r3,r3,7
  SHR r3,r3,3
  BCOPY r1,r2,r3
  ; shared guest payload at LBA 640
  LA r1,#PAYW
  LA r2,#IN_PAY
  LD r3,r11,4
  ADDI r3,r3,7
  SHR r3,r3,3
  BCOPY r1,r2,r3
  ; header sector
  LA r1,#HDRW
  LA r2,#IN_HDR
  LA r3,64
  BCOPY r1,r2,r3
  HALT

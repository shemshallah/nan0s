; uni_pack_prod.nas - NaN-native universal product image packer.
;
; The product contract is the x86 image contract: the shared guest lives at
; LBA 129, where every x86 core's loader expects it.  The adapters are placed
; after the guest so one file carries the real product guest and every core.
;
; One staging file is loaded as 8-byte guest words at 0x400000:
;   +0x000000  i386 signed boot window (129 sectors)
;   +0x040000  x86-64 signed boot window (129 sectors)
;   +0x080000  A64 core blob
;   +0x100000  clean NANUNI1 header sector
;   +0x180000  four size words (far pad, LE32 payload, near pad):
;              i386 bytes, x64 bytes, A64 bytes, guest bytes
;   +0x400000  shared product guest raw words (above the 16 MiB output)
;
; Output is 2097152 guest words (16 MiB raw) at 0x600000:
;   LBA 0       i386 window
;   LBA 129     shared guest (ceil(guest_bytes/512) sectors)
;   LBA X       x86-64 window
;   LBA X+129   A64 core
;   LBA ...     NANUNI1 header
.org 0
JMP @main
.equ OUTW    0x600000
.equ IN_I386 0x400000
.equ IN_X64  0x440000
.equ IN_A64  0x480000
.equ IN_GST  0x800000
.equ IN_HDR  0x500000
.equ IN_SIZ  0x580000

main:
  MOVI r13,1
  LA r11,#IN_SIZ
  ; zero the 16 MiB output
  LA r1,#OUTW
  MOVI r2,0
  LA r3,0x200000
  BFILL r1,r2,r3
  ; i386 window at LBA 0
  LA r1,#OUTW
  LA r2,#IN_I386
  LA r3,8256
  BCOPY r1,r2,r3
  ; shared guest at LBA 129
  LD r3,r11,3
  ADDI r3,r3,7
  SHR r3,r3,3
  LA r1,0x602040
  LA r2,#IN_GST
  BCOPY r1,r2,r3
  ; x64 window after the guest
  LD r4,r11,3
  ADDI r4,r4,511
  SHR r4,r4,9
  ADDI r5,r4,129          ; XLBA
  SHL r6,r5,6
  LA r1,#OUTW
  ADD r1,r1,r6
  LA r2,#IN_X64
  LA r3,8256
  BCOPY r1,r2,r3
  ; A64 core after the x64 window
  ADDI r7,r5,129          ; ALBA
  SHL r8,r7,6
  LA r1,#OUTW
  ADD r1,r1,r8
  LA r2,#IN_A64
  LD r3,r11,2
  ADDI r3,r3,7
  SHR r3,r3,3
  BCOPY r1,r2,r3
  ; header after the A64 core
  LD r4,r11,2
  ADDI r4,r4,511
  SHR r4,r4,9
  ADD r7,r7,r4            ; HLBA
  SHL r8,r7,6
  LA r1,#OUTW
  ADD r1,r1,r8
  LA r2,#IN_HDR
  LA r3,64
  BCOPY r1,r2,r3
  HALT

; addr_h_test.nas - ADDRH high-half bank and out-of-range address trap.
; ADDRH=1 selects the 64 MiB bank at 0x18000000; ADDRH=0 the low G.
; ADDRH=2 must trap !A instead of wrapping.
.org 0
MOVI r13,1
MOVI r14,0xE000
MOVI r1,1
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LA r2,0x1234
ST r2,r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
LA r1,4
LA r2,0x5678
ST r2,r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
MOVI r1,0x4E15
INL r3,r1
MOVI r4,1
CMP r3,r4
JMP[NE] @bad
; bank 2 at 0x14000000
MOVI r1,2
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LA r2,0xBEEF
ST r2,r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
MOVI r1,0x4E15
INL r3,r1
MOVI r4,2
CMP r3,r4
JMP[NE] @bad
MOVI r1,0
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0x1000
LA r2,0x9ABC
ST r2,r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
MOVI r1,72
PUTC r1
MOVI r1,10
PUTC r1
MOVI r1,3
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LD r3,r1,0
HALT
bad:
MOVI r1,33
PUTC r1
MOVI r1,10
PUTC r1
HALT
.org 0x10000

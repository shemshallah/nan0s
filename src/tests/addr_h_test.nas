; addr_h_test.nas - ADDRH high-half banks and out-of-range address trap.
; ADDRH=0 low G; 1..4 map 64 MiB banks at 0x18000000, 0x14000000,
; 0x10000000 and 0x1C000000.  x64 adds bank 5 at virtual 4 GiB backed by
; physical 0x4000000; i386 still traps !A.  ADDRH>=6 always traps !A.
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
; bank 3 at 0x10000000
MOVI r1,3
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LA r2,0xCAFE
ST r2,r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
LA r1,4
LA r2,0xFEED
ST r2,r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
; bank 4 at 0x1C000000
MOVI r1,4
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LA r2,0xD00D
ST r2,r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
LA r1,4
LA r2,0xF00D
ST r2,r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
; bank 1 must still hold 0x1234: no aliasing across banks
MOVI r1,1
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LD r3,r1,0
LA r2,0x1234
CMP r3,r2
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
; bank 5: x64 virtual 4 GiB -> physical 0x4000000.  i386 traps here.
MOVI r1,5
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LA r2,0x5A5A
ST r2,r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
; normal bank0 word 0x7C0000 aliases physical 0x4000000
MOVI r1,0
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0x7C0000
LD r3,r1,0
LA r2,0x5A5A
CMP r3,r2
JMP[NE] @bad
LA r2,0xA5A5
ST r2,r1,1
; and back through bank 5
MOVI r1,5
MOVI r2,0x4E15
OUTL r1,r2
LA r1,1
LD r3,r1,0
LA r2,0xA5A5
CMP r3,r2
JMP[NE] @bad
; high word index 1: FS base 36 GiB -> physical 0x4400000
MOVI r1,1
MOVI r2,0x4E14
OUTL r1,r2
LA r1,0
LA r2,0x3C3C
ST r2,r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
; normal bank0 word 0x840000 aliases physical 0x4400000
MOVI r1,0
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0x840000
LD r3,r1,0
LA r2,0x3C3C
CMP r3,r2
JMP[NE] @bad
MOVI r1,86
PUTC r1
; ADDRH=6 must still trap
MOVI r1,6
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

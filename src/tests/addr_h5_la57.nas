; addr_h5_la57.nas - 5-level PML5[1] virtual bank probe.
;
; ADDRX high word 8192 selects FS base 256 TiB + 4 GiB.  ADDRH=5 then uses
; a 64-bit high word + 32-bit low word; the shim maps this window through
; PML5[1] -> PML4[0] -> PDPT[4] -> PD to physical 0x4800000.
.org 0
MOVI r13,1
MOVI r14,0xE000
; bank 5, high index 8192
MOVI r1,5
MOVI r2,0x4E15
OUTL r1,r2
MOVI r1,8192
MOVI r2,0x4E14
OUTL r1,r2
LA r1,0
LA r2,0x6B6B
ST r2,r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
; normal bank0 word 0x8C0000 aliases physical 0x4800000
MOVI r1,0
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0x8C0000
LD r3,r1,0
LA r2,0x6B6B
CMP r3,r2
JMP[NE] @bad
LA r2,0xD7D7
ST r2,r1,1
; and back through the high index
MOVI r1,5
MOVI r2,0x4E15
OUTL r1,r2
LA r1,1
LD r3,r1,0
LA r2,0xD7D7
CMP r3,r2
JMP[NE] @bad
; bank5 tensor-style dot: low [1,2,3,4] . high [5,6,7,8] = 70
LA r1,0x1000
LA r2,1
ST r2,r1,0
LA r2,2
ST r2,r1,1
LA r2,3
ST r2,r1,2
LA r2,4
ST r2,r1,3
MOVI r1,5
MOVI r2,0x4E15
OUTL r1,r2
LA r1,2
LA r2,5
ST r2,r1,0
LA r2,6
ST r2,r1,1
LA r2,7
ST r2,r1,2
LA r2,8
ST r2,r1,3
MOVI r4,0
MOVI r5,0
dot_l:
MOVI r6,4
CMP r5,r6
JMP[GE] @dot_d
LA r1,0x1000
ADD r1,r1,r5
LD r6,r1,0
LA r1,2
ADD r1,r1,r5
LD r7,r1,0
MUL r8,r6,r7
ADD r4,r4,r8
ADD r5,r5,r13
JMP @dot_l
dot_d:
LA r2,70
CMP r4,r2
JMP[NE] @bad
MOVI r1,80
PUTC r1
MOVI r1,65
PUTC r1
MOVI r1,83
PUTC r1
MOVI r1,83
PUTC r1
MOVI r1,10
PUTC r1
HALT
bad:
MOVI r1,33
PUTC r1
MOVI r1,10
PUTC r1
HALT

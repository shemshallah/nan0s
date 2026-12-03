; addr_h_core_test.nas - ADDRH banks on the portable C core.
; The C core implements banks 1..4 (64 MiB each) and traps !A for bank >= 5,
; matching the i386 native core.  Bank 0 is the normal guest memory and must
; not alias any bank.
.org 0
JMP @start
bad:
MOVI r1,70
PUTC r1
MOVI r1,10
PUTC r1
HALT
start:
MOVI r13,1
MOVI r14,0xE000
; bank 1: words 0 and 4
MOVI r1,1
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LA r2,0x1234
ST r2,r1,0
LA r1,4
LA r2,0x5678
ST r2,r1,0
; bank 2: distinct values
MOVI r1,2
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LA r2,0xBEEF
ST r2,r1,0
LA r1,4
LA r2,0xCAFE
ST r2,r1,0
; bank 3: byte access at byte offset 1
MOVI r1,3
MOVI r2,0x4E15
OUTL r1,r2
LA r1,1
LA r2,0x5A
STB r2,r1,0
LA r1,1
LDB r3,r1,0
CMP r3,r2
JMP[NE] @bad
; bank 4: word store + load
MOVI r1,4
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LA r2,0xD00D
ST r2,r1,0
LA r1,0
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
; bank 1 still holds its own words, and bank 2 holds its own
MOVI r1,1
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LD r3,r1,0
LA r2,0x1234
CMP r3,r2
JMP[NE] @bad
LA r1,4
LD r3,r1,0
LA r2,0x5678
CMP r3,r2
JMP[NE] @bad
MOVI r1,2
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LD r3,r1,0
LA r2,0xBEEF
CMP r3,r2
JMP[NE] @bad
; INL reports the selected bank
MOVI r1,0x4E15
INL r3,r1
MOVI r4,2
CMP r3,r4
JMP[NE] @bad
; bank 0 is independent and sees its own word
MOVI r1,0
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0x1000
LA r2,0x9ABC
ST r2,r1,0
LA r1,0x1000
LD r3,r1,0
CMP r3,r2
JMP[NE] @bad
; success marker, then an out-of-range bank must trap !A on access
MOVI r1,72
PUTC r1
MOVI r1,10
PUTC r1
MOVI r1,6
MOVI r2,0x4E15
OUTL r1,r2
LA r1,0
LD r3,r1,0
JMP @bad

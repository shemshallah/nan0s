; sha_port_test.nas - exercise the 0x4E16..0x4E1A SHA-256 guest service.
; The core scratch is at 64 MiB, so boot with -m 128 (the gate does).
.org 0
JMP @main
.equ BUF 0x8000
.equ DIG 0x8010
.equ DB  0x20040
main:
MOVI r13,1
MOVI r14,0xE000
; "abc\0"
LA r1,0x00636261
ST r1,r0,#BUF
MOVI r1,#BUF
MOVI r2,4
MOVI r3,#DIG
MOVI r4,0x4E16
OUTL r1,r4
MOVI r4,0x4E17
OUTL r2,r4
MOVI r4,0x4E18
OUTL r3,r4
MOVI r4,0x4E19
MOVI r5,1
OUTL r5,r4
MOVI r4,0x4E1A
INL r5,r4
MOVI r6,1
CMP r5,r6
JMP[NE] @bad
; print 32 digest bytes as hex
LA r10,#DB
MOVI r11,32
hex_l:
LDB r1,r10,0
CALL @hex2
ADDI r10,r10,1
SUB r11,r11,r13
JMP[NE] @hex_l
MOVI r1,10
PUTC r1
HALT
bad:
MOVI r1,33
PUTC r1
MOVI r1,10
PUTC r1
HALT
hex2:
ST r15,r14,0
ADD r14,r14,r13
MOVI r5,15
ADD r6,r1,r0
SHR r4,r6,4
CALL @hexd
BOOL.8 r4,r6,r5
CALL @hexd
SUB r14,r14,r13
LD r15,r14,0
RET
hexd:
MOVI r7,10
CMP r4,r7
JMP[LT] @hd_n
ADDI r4,r4,7
hd_n:
ADDI r4,r4,48
PUTC r4
RET

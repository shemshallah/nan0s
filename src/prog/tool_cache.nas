; tool_cache.nas - one-instruction native cache template for builder tools.
; The builder substitutes @CACHE_N@ and includes tool_words.nas.
.org 0
JMP @main
.include "../../../src/translate/x64_block.nas"
main:
MOVI r13,1
LA r14,0x1F0000
MOVI r2,0
ST r2,r0,@gpc
g_l:
LD r10,r0,@gpc
MOVI r11,@CACHE_N@
CMP r10,r11
JMP[EQ] @g_done
LA r1,@words
ADD r1,r1,r10
MOVI r2,1
LA r3,0x100000
SHL r4,r10,9
ADD r3,r3,r4
ADD r4,r10,r13
CALL @x64_block
LA r1,@words
LD r10,r0,@gpc
ADD r1,r1,r10
LD r5,r1,0
LDN r2,r1,0
SHR r6,r5,24
CMP r6,r0
JMP[NE] @g_m1
MOVI r2,0xFF
JMP @g_m2
g_m1:
CMP r2,r0
JMP[NE] @g_m2
MOVI r2,0
g_m2:
LA r3,0x300000
ADD r3,r3,r10
STB r2,r3,0
LD r10,r0,@gpc
ADDI r10,r10,1
ST r10,r0,@gpc
JMP @g_l
g_done:
MOVI r1,89
PUTC r1
HALT
gpc:
.word 0
.org 0x9000
words:
.include "tool_words.nas"

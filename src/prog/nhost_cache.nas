; nhost_cache.nas - translate the compiled nhost word image into x86-64 blocks.
; This file is a template: tools/nhost_cache_build.sh copies it to
; build/nhost_cache and substitutes @CACHE_N@ with the number of nhost words.
; The word table (nhost_words.nas, full .raw words with NaN headers) and
; nhost.nan must be in the same directory.
;
; Output: one 512-byte block per guest PC at byte address 0x100000, and one
; predicate mask byte per PC at byte address 0x400000.  The mask uses the same
; rule as the native interpreter: 0xFF for BOOL, otherwise the header class
; nibble (1=LT, 2=EQ/zero, 4=GT).  The translator runs under the reference VM
; with the kernel ABI symbols overridden by nmk.awk's X64_* environment.
.org 0
JMP @main
.include "../../src/translate/x64_block.nas"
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
; predicate mask for this instruction, from the header class nibble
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
LA r3,0x400000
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
.include "nhost_words.nas"

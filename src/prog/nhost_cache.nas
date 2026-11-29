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
;
; Fallthrough chaining: when a block ends with the standard
; "mov [XPC],pc+1 ; ret" epilogue, replace the ret with an inline predicate
; check (test FLAGM,next_mask) and a direct jmp to the next 512-byte slot.
; The dispatcher is only re-entered on a predicate miss, control transfer,
; halt/trap, or the end of the cache.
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
ST r1,r0,@dc_len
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
; ---- fallthrough chain patch -------------------------------------------
; Only the standard fallthrough epilogue is patched:
;   C7 04 25 D4 80 00 00 <next32> C3
; The immediate is checked against pc+1, so calls/jumps to another target
; are left to the dispatcher.
LD r1,r0,@dc_len
CMP r1,r0
JMP[EQ] @g_adv
MOVI r7,12
CMP r1,r7
JMP[LT] @g_adv
LD r10,r0,@gpc
ADD r11,r10,r13
MOVI r12,@CACHE_N@
CMP r11,r12
JMP[GE] @g_adv
; r6 = slot + len - 12
LA r6,0x100000
SHL r7,r10,9
ADD r6,r6,r7
ADD r6,r6,r1
ADDI r6,r6,-12
LDB r7,r6,0
MOVI r8,0xC7
CMP r7,r8
JMP[NE] @g_adv
LDB r7,r6,1
MOVI r8,0x04
CMP r7,r8
JMP[NE] @g_adv
LDB r7,r6,2
MOVI r8,0x25
CMP r7,r8
JMP[NE] @g_adv
LDB r7,r6,3
MOVI r8,0xD4
CMP r7,r8
JMP[NE] @g_adv
LDB r7,r6,4
MOVI r8,0x80
CMP r7,r8
JMP[NE] @g_adv
LDB r7,r6,5
CMP r7,r0
JMP[NE] @g_adv
LDB r7,r6,6
CMP r7,r0
JMP[NE] @g_adv
; immediate == pc+1 ?
LDB r7,r6,7
MOVI r8,255
BOOL.8 r9,r11,r8
CMP r7,r9
JMP[NE] @g_adv
LDB r7,r6,8
SHR r9,r11,8
BOOL.8 r9,r9,r8
CMP r7,r9
JMP[NE] @g_adv
LDB r7,r6,9
CMP r7,r0
JMP[NE] @g_adv
LDB r7,r6,10
CMP r7,r0
JMP[NE] @g_adv
LDB r7,r6,11
MOVI r8,0xC3
CMP r7,r8
JMP[NE] @g_adv
; next predicate mask
LA r1,@words
ADD r1,r1,r11
LD r5,r1,0
LDN r2,r1,0
SHR r6,r5,24
CMP r6,r0
JMP[NE] @dc_m1
MOVI r2,0xFF
JMP @dc_mask
dc_m1:
CMP r2,r0
JMP[NE] @dc_mask
MOVI r2,0
dc_mask:
CMP r2,r0
JMP[EQ] @g_adv
; r5 = slot + len - 1 (the old ret byte, stub start)
LD r1,r0,@dc_len
LA r5,0x100000
SHL r6,r10,9
ADD r5,r5,r6
ADD r5,r5,r1
SUB r5,r5,r13
MOVI r7,490
CMP r1,r7
JMP[GT] @g_adv
MOVI r7,0xFF
CMP r2,r7
JMP[EQ] @dc_u
; test dword [0x8040], mask : F7 04 25 40 80 00 00 <mask32>
MOVI r7,0xF7
STB r7,r5,0
MOVI r7,0x04
STB r7,r5,1
MOVI r7,0x25
STB r7,r5,2
MOVI r7,0x40
STB r7,r5,3
MOVI r7,0x80
STB r7,r5,4
MOVI r7,0
STB r7,r5,5
STB r7,r5,6
STB r2,r5,7
SHR r7,r2,8
STB r7,r5,8
SHR r7,r2,16
STB r7,r5,9
SHR r7,r2,24
STB r7,r5,10
; jz +5 : 0F 84 05 00 00 00
MOVI r7,0x0F
STB r7,r5,11
MOVI r7,0x84
STB r7,r5,12
MOVI r7,5
STB r7,r5,13
MOVI r7,0
STB r7,r5,14
STB r7,r5,15
STB r7,r5,16
; jmp next slot: E9 rel32, rel = 491 - len
MOVI r7,0xE9
STB r7,r5,17
MOVI r7,491
SUB r7,r7,r1
STB r7,r5,18
SHR r7,r7,8
STB r7,r5,19
SHR r7,r7,8
STB r7,r5,20
SHR r7,r7,8
STB r7,r5,21
MOVI r7,0xC3
STB r7,r5,22
JMP @g_adv
dc_u:
; unconditional jmp: E9 rel32, rel = 508 - len
MOVI r7,0xE9
STB r7,r5,0
MOVI r7,508
SUB r7,r7,r1
STB r7,r5,1
SHR r7,r7,8
STB r7,r5,2
SHR r7,r7,8
STB r7,r5,3
SHR r7,r7,8
STB r7,r5,4
g_adv:
LD r10,r0,@gpc
ADDI r10,r10,1
ST r10,r0,@gpc
JMP @g_l
g_done:
MOVI r1,89
PUTC r1
HALT
dc_len:
.word 0
gpc:
.word 0
.org 0x9000
words:
.include "nhost_words.nas"

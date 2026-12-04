; nnuma_import_test.nas - pure-NaN importer differential proof.
.org 0
JMP @main
.include "../lib/nnuma_import.nas"
.include "nnuma_map.nas"
.include "nnuma_import_src.nas"

.equ OUTBUF 0x9400
ctx:
.word 0,0,0,0,0,0,0,0

main:
MOVI r13,1
MOVI r14,0x6000
LA r1,@nnuma_import_src
LA r2,#OUTBUF
CALL @nnuma_import
CMP r1,r0
JMP[NE] @fail

; imported table must be word-identical to the synthetic map
LA r3,@map
LA r4,#OUTBUF
MOVI r5,100
cmp_l:
CMP r5,r0
JMP[EQ] @cmp_done
LD r6,r3,0
LD r7,r4,0
CMP r6,r7
JMP[NE] @fail
ADDI r3,r3,1
ADDI r4,r4,1
SUB r5,r5,r13
JMP @cmp_l
cmp_done:
; and it must pass the normal parser
LA r1,#OUTBUF
LA r2,@ctx
CALL @nnuma_init
CMP r1,r0
JMP[NE] @fail
LA r1,@ctx
CALL @nnuma_verify
CMP r1,r0
JMP[NE] @fail
MOVI r1,79
PUTC r1
MOVI r1,10
PUTC r1
HALT
fail:
MOVI r1,70
PUTC r1
MOVI r1,10
PUTC r1
HALT

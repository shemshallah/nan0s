; ngguf_q5_test.nas - Q5_0/Q5_1 block conversion and BF16 widening.
;
; Builds real class-20 storage capabilities and nkv views, then exercises
; ngguf_blocks_to_nq4 and ngguf_bf16_to_f32 without a full GGUF header.  The
; parser's Q5/BF16 size/view rules are covered by ngguf_q5_gate's source
; checks and by the full-image gates once a Q5 GGUF fixture is added.
.org 0
JMP @main
.org 0x4000
.include "../lib/ngguf.nas"

main:
MOVI r13,1
MOVI r14,0x7000
CALL @nobj_init

; storage cap over the packed-byte image at byte address 0x18000 (256 B)
LA r1,0x18000
MOVI r2,0
MOVI r3,256
MOVI r4,0
MOVI r5,1
MOVI r6,0
CALL @nkv_storage_create
CMP r1,r0
JMP[EQ] @fail
ST r1,r0,@scap

; ---- Q5_0 record + view over bytes 0..21 ----
MOVI r1,1
CALL @stage
LA r1,@scap
LD r1,r1,0
MOVI r2,0
MOVI r3,0
MOVI r4,22
MOVI r5,0
MOVI r6,0
MOVI r7,1
LA r8,@shape22
LA r9,@rec0
ADDI r9,r9,#NG_T_VIEW
CALL @nkv_view_create
CMP r1,r0
JMP[NE] @fail
LA r1,@rec0
LA r2,#NG_ENTRY_MAGIC
ST r2,r1,#NG_T_MAGIC
MOVI r2,#NG_DT_Q5_0
ST r2,r1,#NG_T_DTYPE
MOVI r2,1
ST r2,r1,#NG_T_BLOCKS
ST r0,r1,#NG_T_BLOCKS+1
MOVI r2,32
ST r2,r1,#NG_T_COUNT
ST r0,r1,#NG_T_COUNT+1
MOVI r2,22
ST r2,r1,#NG_T_SIZE
ST r0,r1,#NG_T_SIZE+1
LA r2,@dst
MOVI r3,1
CALL @ngguf_blocks_to_nq4
CMP r1,r13
JMP[NE] @fail
LA r2,@dst
LD r1,r2,0
LA r3,0x3F000000
CMP r1,r3
JMP[NE] @fail
LD r1,r2,1
LA r3,0x80000001
CMP r1,r3
JMP[NE] @fail
LD r1,r2,2
LA r3,0x000000F1
CMP r1,r3
JMP[NE] @fail
LD r1,r2,5
LA r3,0xFF000000
CMP r1,r3
JMP[NE] @fail

; ---- Q5_1 record + view over bytes 32..55 ----
MOVI r1,2
CALL @stage
LA r1,@scap
LD r1,r1,0
MOVI r2,32
MOVI r3,0
MOVI r4,24
MOVI r5,0
MOVI r6,0
MOVI r7,1
LA r8,@shape24
LA r9,@rec1
ADDI r9,r9,#NG_T_VIEW
CALL @nkv_view_create
CMP r1,r0
JMP[NE] @fail
LA r1,@rec1
LA r2,#NG_ENTRY_MAGIC
ST r2,r1,#NG_T_MAGIC
MOVI r2,#NG_DT_Q5_1
ST r2,r1,#NG_T_DTYPE
MOVI r2,1
ST r2,r1,#NG_T_BLOCKS
ST r0,r1,#NG_T_BLOCKS+1
MOVI r2,32
ST r2,r1,#NG_T_COUNT
ST r0,r1,#NG_T_COUNT+1
MOVI r2,24
ST r2,r1,#NG_T_SIZE
ST r0,r1,#NG_T_SIZE+1
LA r2,@dst
MOVI r3,1
CALL @ngguf_blocks_to_nq4
CMP r1,r13
JMP[NE] @fail
LA r2,@dst
LD r1,r2,0
LA r3,0x3E800000
CMP r1,r3
JMP[NE] @fail
LD r1,r2,1
LA r3,0x3F800000
CMP r1,r3
JMP[NE] @fail
LD r1,r2,2
LA r3,0x80000001
CMP r1,r3
JMP[NE] @fail
LD r1,r2,3
LA r3,0x000000F1
CMP r1,r3
JMP[NE] @fail
LD r1,r2,6
LA r3,0xFF000000
CMP r1,r3
JMP[NE] @fail

; ---- BF16 record + view over bytes 64..71 ----
MOVI r1,3
CALL @stage
LA r1,@scap
LD r1,r1,0
MOVI r2,64
MOVI r3,0
MOVI r4,8
MOVI r5,0
MOVI r6,0
MOVI r7,1
LA r8,@shape8
LA r9,@recb
ADDI r9,r9,#NG_T_VIEW
CALL @nkv_view_create
CMP r1,r0
JMP[NE] @fail
LA r1,@recb
LA r2,#NG_ENTRY_MAGIC
ST r2,r1,#NG_T_MAGIC
MOVI r2,#NG_DT_BF16
ST r2,r1,#NG_T_DTYPE
ST r0,r1,#NG_T_BLOCKS
ST r0,r1,#NG_T_BLOCKS+1
MOVI r2,4
ST r2,r1,#NG_T_COUNT
ST r0,r1,#NG_T_COUNT+1
MOVI r2,8
ST r2,r1,#NG_T_SIZE
ST r0,r1,#NG_T_SIZE+1
LA r2,@f32out
MOVI r3,4
CALL @ngguf_bf16_to_f32
MOVI r3,4
CMP r1,r3
JMP[NE] @fail
LA r2,@f32out
LD r1,r2,0
LA r3,0x3F800000
CMP r1,r3
JMP[NE] @fail
LD r1,r2,1
LA r3,0xBF800000
CMP r1,r3
JMP[NE] @fail
LD r1,r2,2
CMP r1,r0
JMP[NE] @fail
LD r1,r2,3
LA r3,0x7F800000
CMP r1,r3
JMP[NE] @fail

MOVI r1,79
PUTC r1
HALT

fail:
LA r2,@stagev
LD r1,r2,0
PUTC r1
MOVI r1,70
PUTC r1
HALT

stage:
LA r2,@stagev
ST r1,r2,0
RET

; ---------------------------------------------------------------------------
; Packed-byte image at byte address 0x18000: 4-byte words, little endian.
; Q5_0 block bytes 0..21: 3F 00 (d=0.5 f16), 01 00 00 80 (qh), F1 00 .. FF
; Q5_1 block bytes 32..55: 00 34 (d=0.25 f16), 00 3C (m=1.0 f16), qh, qs
; BF16 bytes 64..71: 3F80 BF80 0000 7F80
.org 0x6000
img:
.word 0x00013800, 0x00F18000, 0x00000000, 0x00000000, 0x00000000, 0x0000FF00
.word 0x00000000, 0x00000000
.word 0x3C003400, 0x80000001, 0x000000F1, 0x00000000, 0x00000000, 0xFF000000
.word 0x00000000, 0x00000000
.word 0xBF803F80, 0x7F800000

.org 0x6200
scap:
.word 0
stagev:
.word 0
shape22:
.word 22
shape24:
.word 24
shape8:
.word 8
rec0:
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
rec1:
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
recb:
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
dst:
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
f32out:
.word 0,0,0,0

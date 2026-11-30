; ngguf_q5_parse_test.nas - GGUF Q5_0/Q5_1/BF16 parse + conversion.
;
; Minimal v3 image: one u32 metadata key, three rank-1 tensors, data at 192.
; Proves dtype/size/block/view rules for Q5_0 (22 B), Q5_1 (24 B) and BF16
; (2 B/element), then feeds the parsed records to ngguf_blocks_to_nq4 and
; ngguf_bf16_to_f32.
.org 0
JMP @main
.org 0x4000
.include "../lib/ngguf.nas"

main:
MOVI r13,1
MOVI r14,0x7000
CALL @nobj_init
LA r1,0x18000
MOVI r2,0
MOVI r3,264
MOVI r4,0
MOVI r5,1
MOVI r6,0
CALL @nkv_storage_create
CMP r1,r0
JMP[EQ] @fail
ST r1,r0,@scap

MOVI r1,1
CALL @stage
LA r1,@scap
LD r1,r1,0
LA r2,@ghdr
LA r3,@gtens
MOVI r4,3
CALL @ngguf_parse
CMP r1,r0
JMP[NE] @fail

LA r4,@ghdr
LD r1,r4,#NG_H_MAGIC
LA r2,#NG_MAGIC
CMP r1,r2
JMP[NE] @fail
LD r1,r4,#NG_H_VERSION
MOVI r2,3
CMP r1,r2
JMP[NE] @fail
LD r1,r4,#NG_H_NTENSOR
MOVI r2,3
CMP r1,r2
JMP[NE] @fail
LD r1,r4,#NG_H_NKV
MOVI r2,1
CMP r1,r2
JMP[NE] @fail
LD r1,r4,#NG_H_ALIGN
MOVI r2,32
CMP r1,r2
JMP[NE] @fail
LD r1,r4,#NG_H_METAEND
MOVI r2,57
CMP r1,r2
JMP[NE] @fail
LD r1,r4,#NG_H_INFOEND
LA r2,186
CMP r1,r2
JMP[NE] @fail
LD r1,r4,#NG_H_DATAOFF
LA r2,192
CMP r1,r2
JMP[NE] @fail
LD r1,r4,#NG_H_PARSED
MOVI r2,3
CMP r1,r2
JMP[NE] @fail

; ---- tensor 0: q5_0.weight, 32 elements, 22 bytes ----
MOVI r1,2
CALL @stage
LA r6,@gtens
LD r1,r6,#NG_T_DTYPE
MOVI r2,#NG_DT_Q5_0
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_DIMS
MOVI r2,32
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_ABSOFF
LA r2,192
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_SIZE
MOVI r2,22
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_COUNT
MOVI r2,32
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_BLOCKS
MOVI r2,1
CMP r1,r2
JMP[NE] @fail
ADDI r4,r6,#NG_T_VIEW
LD r1,r4,#NKV_V_DTYPE
CMP r1,r0
JMP[NE] @fail
LD r1,r4,#NKV_V_SIZE
MOVI r2,22
CMP r1,r2
JMP[NE] @fail
LA r1,@gtens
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

; ---- tensor 1: q5_1.weight, 32 elements, 24 bytes ----
MOVI r1,3
CALL @stage
LA r6,@gtens
ADDI r6,r6,64
LD r1,r6,#NG_T_DTYPE
MOVI r2,#NG_DT_Q5_1
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_ABSOFF
LA r2,224
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_SIZE
MOVI r2,24
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_BLOCKS
MOVI r2,1
CMP r1,r2
JMP[NE] @fail
LA r1,@gtens
ADDI r1,r1,64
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

; ---- tensor 2: bf16.weight, 4 elements, 8 bytes ----
MOVI r1,4
CALL @stage
LA r6,@gtens
ADDI r6,r6,128
LD r1,r6,#NG_T_DTYPE
MOVI r2,#NG_DT_BF16
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_ABSOFF
LA r2,256
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_SIZE
MOVI r2,8
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_COUNT
MOVI r2,4
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#NG_T_BLOCKS
CMP r1,r0
JMP[NE] @fail
LA r1,@gtens
ADDI r1,r1,128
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
; GGUF v3 image, 264 bytes: header, one general.alignment key, three tensor
; infos, data at 192 (Q5_0@192, Q5_1@224, BF16@256).
.org 0x6000
img:
.word 0x46554747, 0x00000003, 0x00000003, 0x00000000, 0x00000001, 0x00000000, 0x00000011, 0x00000000
.word 0x656E6567, 0x2E6C6172, 0x67696C61, 0x6E656D6E, 0x00000474, 0x00002000, 0x00000B00, 0x00000000
.word 0x5F357100, 0x65772E30, 0x74686769, 0x00000001, 0x00000020, 0x00000000, 0x00000006, 0x00000000
.word 0x00000000, 0x0000000B, 0x00000000, 0x315F3571, 0x6965772E, 0x01746867, 0x20000000, 0x00000000
.word 0x07000000, 0x20000000, 0x00000000, 0x0B000000, 0x00000000, 0x62000000, 0x2E363166, 0x67696577
.word 0x00017468, 0x00040000, 0x00000000, 0x001E0000, 0x00400000, 0x00000000, 0x00000000, 0x00000000
.word 0x00013800, 0x00F18000, 0x00000000, 0x00000000, 0x00000000, 0x0000FF00, 0x00000000, 0x00000000
.word 0x3C003400, 0x80000001, 0x000000F1, 0x00000000, 0x00000000, 0xFF000000, 0x00000000, 0x00000000
.word 0xBF803F80, 0x7F800000

.org 0x6200
scap:
.word 0
stagev:
.word 0
ghdr:
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
gtens:
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
dst:
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
f32out:
.word 0,0,0,0

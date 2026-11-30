; nsafetensors_bf16_test.nas - safetensors BF16 record + exact widening.
;
; One BF16 tensor [4] in a 65-byte JSON header.  The parser maps BF16 to
; record dtype 3 with a raw u8 view; nsafetensors_bf16_to_f32 widens the
; four values 1.0, -1.0, 0.0, +inf exactly.
.org 0
JMP @main
.org 0x4000
.include "../lib/nsafetensors.nas"

main:
MOVI r13,1
MOVI r14,0x7000
CALL @nobj_init
LA r1,0x24000
MOVI r2,0
MOVI r3,81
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
LA r2,@shdr
LA r3,@stens
MOVI r4,1
CALL @nsafetensors_parse
CMP r1,r0
JMP[NE] @fail
LA r4,@shdr
LD r1,r4,#SF_H_MAGIC
LA r2,#SF_MAGIC
CMP r1,r2
JMP[NE] @fail
LD r1,r4,#SF_H_PARSED
MOVI r2,1
CMP r1,r2
JMP[NE] @fail
LD r1,r4,#SF_H_LEN
MOVI r2,65
CMP r1,r2
JMP[NE] @fail
LD r1,r4,#SF_H_DATAOFF
LA r2,73
CMP r1,r2
JMP[NE] @fail

MOVI r1,2
CALL @stage
LA r6,@stens
LD r1,r6,#SF_T_MAGIC
LA r2,#SF_TMAGIC
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#SF_T_DTYPE
MOVI r2,3
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#SF_T_RANK
MOVI r2,1
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#SF_T_SHAPE
MOVI r2,4
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#SF_T_BEGIN
CMP r1,r0
JMP[NE] @fail
LD r1,r6,#SF_T_END
MOVI r2,8
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#SF_T_ABS
LA r2,73
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#SF_T_SIZE
MOVI r2,8
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#SF_T_COUNT
MOVI r2,4
CMP r1,r2
JMP[NE] @fail
LD r1,r6,#SF_T_NAMELEN
MOVI r2,11
CMP r1,r2
JMP[NE] @fail
ADDI r4,r6,#SF_T_VIEW
LD r1,r4,#NKV_V_DTYPE
CMP r1,r0
JMP[NE] @fail
LD r1,r4,#NKV_V_SIZE
MOVI r2,8
CMP r1,r2
JMP[NE] @fail

MOVI r1,3
CALL @stage
LA r1,@stens
LA r2,@f32out
MOVI r3,4
CALL @nsafetensors_bf16_to_f32
MOVI r3,4
CMP r1,r3
JMP[NE] @fail
LA r5,@f32out
LD r1,r5,0
LA r2,0x3F800000
CMP r1,r2
JMP[NE] @fail
LD r1,r5,1
LA r2,0xBF800000
CMP r1,r2
JMP[NE] @fail
LD r1,r5,2
CMP r1,r0
JMP[NE] @fail
LD r1,r5,3
LA r2,0x7F800000
CMP r1,r2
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
; u64 header len 65, JSON, then BF16 data at byte 73.
.org 0x9000
img:
.word 0x00000041,0x00000000,0x6662227B,0x772E3631,0x68676965,0x7B3A2274,0x79746422,0x3A226570
.word 0x31464222,0x222C2236,0x70616873,0x5B3A2265,0x222C5D34,0x61746164,0x66666F5F,0x73746573
.word 0x305B3A22,0x7D5D382C,0x803F807D,0x800000BF,0x0000007F

.org 0xA000
scap:
.word 0
stagev:
.word 0
shdr:
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
stens:
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
f32out:
.word 0,0,0,0

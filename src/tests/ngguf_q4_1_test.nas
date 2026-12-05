; ngguf_q4_1_test.nas - GGUF Q4_1 parse -> expanded block -> dot/GEMV.
;
; Minimal GGUF v3: one Q4_1 tensor "q41wt" [32], data at byte 64:
;   f16 d=2.0, f16 m=-1.0, payload low nibbles 0..15 / high 15..0.
; Proves:
;  - ngguf_parse records dtype 3, 1 block, abs 64, size 20;
;  - ngguf_blocks_to_nq4 converts f16 d/m to f32 d/m and copies payload bytes;
;  - nq4_1_dot32 over all-ones acts is 448.0 and the 1-row GEMV agrees.
; Prints O on success, F on failure.

.org 0
JMP @main

.org 0x9000
gimg:
  .word 0x46554747,0x00000003,0x00000001,0x00000000,0x00000000,0x00000000
  .word 0x00000005,0x00000000,0x77313471,0x00000174,0x00002000,0x00000000
  .word 0x00000300,0x00000000,0x00000000,0x00000000,0xBC004000,0xF0E1D2C3
  .word 0xB4A59687,0x78695A4B,0x3C2D1E0F
ghdr:
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
gtens:
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
q41conv:
  .word 0,0,0,0,0,0
acts:
  .word 0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000
  .word 0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000
  .word 0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000
  .word 0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000,0x3F800000
out:
  .word 0
scap:
  .word 0

.org 0x10000
.include "../lib/nmodel_gguf.nas"

main:
  MOVI r0,0
  MOVI r13,1
  MOVI r14,0x7000
  CALL @nobj_init

  ; storage cap over the image bytes
  LA r1,@gimg
  SHL r1,r1,2
  MOVI r2,0
  MOVI r3,0
  MOVI r4,512
  MOVI r5,1
  MOVI r6,0
  CALL @nkv_storage_create
  CMP r1,r0
  JMP[EQ] @fail
  ST r1,r0,@scap

  LA r1,@scap
  LD r1,r1,0
  LA r2,@ghdr
  LA r3,@gtens
  MOVI r4,1
  CALL @ngguf_parse
  CMP r1,r0
  JMP[NE] @fail
  LA r4,@ghdr
  LD r1,r4,#NG_H_PARSED
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  LA r6,@gtens
  LD r1,r6,#NG_T_DTYPE
  MOVI r2,3
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,#NG_T_BLOCKS
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,#NG_T_ABSOFF
  MOVI r2,64
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,#NG_T_SIZE
  MOVI r2,20
  CMP r1,r2
  JMP[NE] @fail

  ; convert to the 6-word expanded block
  LA r1,@gtens
  LA r2,@q41conv
  MOVI r3,1
  CALL @ngguf_blocks_to_nq4
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  LA r6,@q41conv
  LD r1,r6,0
  LA r2,0x40000000
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,1
  LA r2,0xBF800000
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,2
  LA r2,0xF0E1D2C3
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,5
  LA r2,0x3C2D1E0F
  CMP r1,r2
  JMP[NE] @fail

  ; dot and 1-row GEMV
  LA r1,@q41conv
  LA r2,@acts
  CALL @nq4_1_dot32
  LA r2,0x43E00000
  CMP r1,r2
  JMP[NE] @fail
  LA r1,@q41conv
  MOVI r2,1
  LA r3,@acts
  LA r4,@out
  CALL @nq4_1_gemv
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@out
  LD r1,r1,0
  LA r2,0x43E00000
  CMP r1,r2
  JMP[NE] @fail

  ; mixed-type dispatch: tensor record -> plan -> convert -> q4_1 gemv
  LA r1,@gtens
  LA r2,@q41conv
  MOVI r3,1
  MOVI r4,1
  LA r5,@acts
  LA r6,@out
  CALL @nmod_gemv_gguf
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@out
  LD r1,r1,0
  LA r2,0x43E00000
  CMP r1,r2
  JMP[NE] @fail

  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

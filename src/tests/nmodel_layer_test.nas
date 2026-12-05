; nmodel_layer_test.nas - layer primitives: add, scale, SiLU, SwiGLU.
;
; dst=[1,2,3] + src=[0.5,0.25,0] = [1.5,2.25,3.0];
; then scale by 2 = [3.0,4.5,6.0].  SiLU(0)=0; zero-gate/zero-up SwiGLU=0; non-zero SiLU(1)/SiLU(-1) and
; SwiGLU(1,2) match the host f32 reference bits.
; Prints O on success, F on failure.

.org 0
JMP @main

.org 0x9000
dst:
  .word 0x3F800000,0x40000000,0x40400000
src:
  .word 0x3F000000,0x3E800000,0x00000000
zero3:
  .word 0,0,0
up3:
  .word 0x40400000,0x40800000,0x40A00000
silu_pos:
  .word 0x3F800000
silu_neg:
  .word 0xBF800000
sw_gate:
  .word 0x3F800000
sw_up:
  .word 0x40000000

.org 0x10000
.include "../lib/nmodel.nas"

main:
  MOVI r0,0
  MOVI r13,1
  MOVI r14,0x7000

  LA r1,@dst
  LA r2,@src
  MOVI r3,3
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @fail
  LA r6,@dst
  LD r1,r6,0
  LA r2,0x3FC00000
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,1
  LA r2,0x40100000
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,2
  LA r2,0x40400000
  CMP r1,r2
  JMP[NE] @fail

  LA r1,@dst
  LA r2,0x40000000
  MOVI r3,3
  CALL @nmod_scale
  CMP r1,r0
  JMP[NE] @fail
  LA r6,@dst
  LD r1,r6,0
  LA r2,0x40400000
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,1
  LA r2,0x40900000
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r6,2
  LA r2,0x40C00000
  CMP r1,r2
  JMP[NE] @fail

  LA r1,@zero3
  MOVI r2,3
  CALL @nmod_silu
  CMP r1,r0
  JMP[NE] @fail
  LA r6,@zero3
  LD r1,r6,0
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r6,1
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r6,2
  CMP r1,r0
  JMP[NE] @fail

  LA r1,@zero3
  LA r2,@up3
  MOVI r3,3
  CALL @nmod_swiglu
  CMP r1,r0
  JMP[NE] @fail
  LA r6,@zero3
  LD r1,r6,0
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r6,1
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r6,2
  CMP r1,r0
  JMP[NE] @fail

  ; non-zero SiLU: host f32 reference bits
  LA r1,@silu_pos
  MOVI r2,1
  CALL @nmod_silu
  CMP r1,r0
  JMP[NE] @fail
  LA r6,@silu_pos
  LD r1,r6,0
  LA r2,0x3F3B26A8
  CMP r1,r2
  JMP[NE] @fail

  LA r1,@silu_neg
  MOVI r2,1
  CALL @nmod_silu
  CMP r1,r0
  JMP[NE] @fail
  LA r6,@silu_neg
  LD r1,r6,0
  LA r2,0xBE89B2B1
  CMP r1,r2
  JMP[NE] @fail

  ; SwiGLU(1,2) = SiLU(1)*2
  LA r1,@sw_gate
  LA r2,@sw_up
  MOVI r3,1
  CALL @nmod_swiglu
  CMP r1,r0
  JMP[NE] @fail
  LA r6,@sw_gate
  LD r1,r6,0
  LA r2,0x3FBB26A8
  CMP r1,r2
  JMP[NE] @fail

  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

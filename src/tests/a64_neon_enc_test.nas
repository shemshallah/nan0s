; a64_neon_enc_test.nas - exact NEON encoder words.
; ldr q / str q / sdot / addv / scvtf / fmul / fadd.
.org 0
JMP @main
.org 0x1000
cbuf:
  .word 0,0,0,0,0,0,0,0
.org 0x2000
.include "../translate/common.nas"
.include "../translate/a64.nas"
main:
  MOVI r13,1
  MOVI r14,0x7000
  LA r2,@cbuf
  SHL r2,r2,2

  MOVI r3,0
  MOVI r4,19
  MOVI r5,0
  CALL @a64_emit_ldr_q
  ADDI r2,r2,4
  MOVI r3,0
  MOVI r4,19
  MOVI r5,0
  CALL @a64_emit_str_q
  ADDI r2,r2,4
  MOVI r3,0
  MOVI r4,1
  MOVI r5,2
  CALL @a64_emit_sdot
  ADDI r2,r2,4
  MOVI r3,0
  MOVI r4,0
  CALL @a64_emit_addv
  ADDI r2,r2,4
  MOVI r3,0
  MOVI r4,1
  CALL @a64_emit_scvtf4
  ADDI r2,r2,4
  MOVI r3,0
  MOVI r4,1
  MOVI r5,2
  CALL @a64_emit_fmul4
  ADDI r2,r2,4
  MOVI r3,0
  MOVI r4,1
  MOVI r5,2
  CALL @a64_emit_fadd4

  LA r6,@cbuf
  LD r7,r6,0
  LA r8,0x3DC00260
  CMP r7,r8
  JMP[NE] @fail
  LD r7,r6,1
  LA r8,0x3D800260
  CMP r7,r8
  JMP[NE] @fail
  LD r7,r6,2
  LA r8,0x4E829420
  CMP r7,r8
  JMP[NE] @fail
  LD r7,r6,3
  LA r8,0x4EB1B800
  CMP r7,r8
  JMP[NE] @fail
  LD r7,r6,4
  LA r8,0x4E21D820
  CMP r7,r8
  JMP[NE] @fail
  LD r7,r6,5
  LA r8,0x6E22DC20
  CMP r7,r8
  JMP[NE] @fail
  LD r7,r6,6
  LA r8,0x4E22D420
  CMP r7,r8
  JMP[NE] @fail
  MOVI r1,79
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

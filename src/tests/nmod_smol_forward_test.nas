; nmod_smol_forward_test.nas - one native token through all 30 layers.
;
; Loads SmolLM2-135M Q4_0 from the ATA disk, then runs token id 1 at position
; 0 through 30 GQA layers and tied Q8 logits.  Prints L after the load and
; T<8 hex digits> with the argmax token id.  F on failure.
.org 0
JMP @main

.org 0x10000
.include "../lib/nmod_smol.nas"

main:
  MOVI r13,1
  MOVI r14,0x7000
  CALL @nobj_init
  LA r1,#SMOL_SECTORS
  LA r2,#SMOL_STAGE_W
  CALL @smol_load
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,76
  PUTC r1

  MOVI r1,1
  LA r2,#SMOL_LOGITS
  CALL @smol_forward1
  CMP r1,r0
  JMP[LT] @fail
  ST r1,r0,0x6F60
  MOVI r1,84
  PUTC r1
  LD r1,r0,0x6F60
  CALL @puthex
  MOVI r1,10
  PUTC r1
  HALT

fail:
  MOVI r1,70
  PUTC r1
  HALT

; r1=value -> 8 uppercase hex digits on serial.
puthex:
  MOVI r2,8
  ADD r3,r1,r0
ph_l:
  SHR r4,r3,28
  MOVI r5,15
  BOOL.8 r4,r4,r5
  MOVI r5,10
  CMP r4,r5
  JMP[LT] @ph_d
  ADDI r4,r4,55
  JMP @ph_p
ph_d:
  ADDI r4,r4,48
ph_p:
  PUTC r4
  SHL r3,r3,4
  SUB r2,r2,r13
  CMP r2,r0
  JMP[NE] @ph_l
  RET

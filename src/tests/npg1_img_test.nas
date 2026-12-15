; npg1_img_test.nas - NPG1 store in the mkimg guest layout: find/get/run.
;
; The image packer places an NPG1 store at word 0x400000 (see npg1_pack.sh).
; This guest looks up "hello", fetches its payload and runs it under n16i;
; the stored program prints 'K', then this guest prints 'OK'.
.org 0
JMP @main
.org 0x1000
.include "../lib/mkprog.nas"
.include "../tools/n16i.nas"

.equ ST 0x400000

main:
  MOVI r13,1
  LA r14,0x100000

  LA r1,#ST
  LA r2,@name
  SHL r2,r2,2
  MOVI r3,5
  CALL @mkprog_find
  CMP r1,r0
  JMP[EQ] @fail
  LA r1,#ST
  LA r2,@name
  SHL r2,r2,2
  MOVI r3,5
  CALL @mkprog_get
  CMP r1,r0
  JMP[EQ] @fail
  ADD r5,r1,r0
  ADD r1,r3,r0
  ADD r2,r5,r0
  MOVI r3,0xFFFF
  ST r0,r0,@ni_outcb
  CALL @n16i_run
  MOVI r1,79
  PUTC r1
  MOVI r1,75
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

name:
.str "hello"

; nanrun_run.nas - load a .nan text file with --load-bytes and execute it.
;
; Source bytes at 0x400000, canonical output words at 0x700000, n16i GB word
; 0x1C0000 with a 0x40000-word window.  Guest PUTC is raw serial output.
.org 0
JMP @main
.org 0x1000
.include "../lib/nanrun.nas"
.include "../tools/n16i.nas"

main:
  MOVI r13,1
  LA r14,0x300000
  LA r1,0x400000
  CALL @nr_scan
  ADD r2,r1,r0
  CMP r2,r0
  JMP[EQ] @fail
  LA r1,0x400000
  LA r3,0x700000
  LA r4,0x40000
  CALL @nanrun_load
  CMP r2,r0
  JMP[NE] @fail
  MOVI r1,0
  LA r2,0x1C0000
  LA r3,0x3FFFF
  CALL @n16i_run
  HALT

fail:
  MOVI r1,70
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

nr_scan:
  ADD r2,r1,r0
nrs_l:
  LDB r3,r2,0
  CMP r3,r0
  JMP[EQ] @nrs_d
  ADDI r2,r2,1
  JMP @nrs_l
nrs_d:
  SUB r1,r2,r1
  RET

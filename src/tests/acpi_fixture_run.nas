; acpi_fixture_run.nas - --load-bytes front end for the ACPI fixture generator.
; Input dump text at byte 0x200000, generated .nas text at byte 0x800000.
; AF_OLEN (word 0x400F) holds the emitted byte length.
.org 0
JMP @main
.org 0x1000
.include "../lib/acpi_fixture.nas"

main:
  MOVI r13,1
  LA r14,0xE000
  LA r1,0x200000
  CALL @af_scan0
  ADD r2,r1,r0
  CMP r2,r0
  JMP[EQ] @fail
  LA r1,0x200000
  LA r3,0x800000
  LA r4,0x10000
  CALL @acpi_fixture_run
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,80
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

af_scan0:
  ADD r2,r1,r0
ascan_l:
  LDB r3,r2,0
  CMP r3,r0
  JMP[EQ] @ascan_d
  ADDI r2,r2,1
  JMP @ascan_l
ascan_d:
  SUB r1,r2,r1
  RET

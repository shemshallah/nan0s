; nnuma_acpi_test.nas - raw RSDP/XSDT/RSDT/SRAT/MADT differential proof.
;
; Builds the nnuma table twice from byte-exact ACPI tables: once through the
; revision-2 XSDT path (RSDP v2), once through the revision-0 RSDT path.  Both
; tables must be word-identical to the synthetic nnuma_map.nas, the normal
; parser/verifier must accept them, the RSDP finder must find the good RSDP,
; and a deliberately bad RSDP checksum must be rejected.

.org 0
JMP @main

.include "../lib/nnuma_acpi.nas"
.include "nnuma_map.nas"

.equ ACPI_SCRATCH 0x3000
.equ ACPI_OUT     0x3800
.equ ACPI_OUT2    0x3A00

ctx:
.word 0,0,0,0,0,0,0,0

main:
  MOVI r13,1
  MOVI r14,0x6000

  ; finder: the good RSDP is at a 16-byte aligned address
  LA r1,@acpi_rsdp
  SHL r1,r1,2
  ADD r2,r1,r0
  ADDI r2,r2,16
  CALL @nnuma_acpi_find
  LA r2,@acpi_rsdp
  SHL r2,r2,2
  CMP r1,r2
  JMP[NE] @fail

  ; finder: bad checksum is rejected
  LA r1,@acpi_rsdp_bad
  SHL r1,r1,2
  ADD r2,r1,r0
  ADDI r2,r2,16
  CALL @nnuma_acpi_find
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[NE] @fail

  ; a corrupted SRAT checksum must be rejected by table validation
  LA r1,@acpi_srat
  SHL r1,r1,2
  ADDI r1,r1,9
  LDB r2,r1,0
  ADDI r2,r2,1
  STB r2,r1,0
  LA r1,@acpi_e820
  LA r2,@acpi_rsdp
  SHL r2,r2,2
  LA r3,#ACPI_OUT
  LA r4,#ACPI_SCRATCH
  MOVI r5,1024
  MOVI r6,1024
  CALL @nnuma_acpi_build
  CMP r1,r0
  JMP[EQ] @fail
  ; restore the checksum byte
  LA r1,@acpi_srat
  SHL r1,r1,2
  ADDI r1,r1,9
  LDB r2,r1,0
  ADDI r2,r2,255
  STB r2,r1,0

  ; build through XSDT (RSDP revision 2)
  LA r1,@acpi_e820
  LA r2,@acpi_rsdp
  SHL r2,r2,2
  LA r3,#ACPI_OUT
  LA r4,#ACPI_SCRATCH
  MOVI r5,1024
  MOVI r6,1024
  CALL @nnuma_acpi_build
  CMP r1,r0
  JMP[NE] @fail

  ; build through RSDT (RSDP revision 0)
  LA r1,@acpi_e820
  LA r2,@acpi_rsdp_v0
  SHL r2,r2,2
  LA r3,#ACPI_OUT2
  LA r4,#ACPI_SCRATCH
  MOVI r5,1024
  MOVI r6,1024
  CALL @nnuma_acpi_build
  CMP r1,r0
  JMP[NE] @fail

  ; bad RSDP must fail before producing a table
  LA r1,@acpi_e820
  LA r2,@acpi_rsdp_bad
  SHL r2,r2,2
  LA r3,#ACPI_OUT2
  LA r4,#ACPI_SCRATCH
  MOVI r5,1024
  MOVI r6,1024
  CALL @nnuma_acpi_build
  CMP r1,r0
  JMP[EQ] @fail

  ; both tables must equal the shared synthetic map word for word
  LA r3,@map
  LA r4,#ACPI_OUT
  MOVI r5,100
  CALL @cmp100
  LA r3,@map
  LA r4,#ACPI_OUT2
  MOVI r5,100
  CALL @cmp100

  ; and the normal parser/verifier must accept the imported table
  LA r1,#ACPI_OUT
  LA r2,@ctx
  CALL @nnuma_init
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@ctx
  CALL @nnuma_verify
  CMP r1,r0
  JMP[NE] @fail

  MOVI r1,79
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

cmp100:
  CMP r5,r0
  JMP[EQ] @cmp_done
  LD r6,r3,0
  LD r7,r4,0
  CMP r6,r7
  JMP[NE] @fail
  ADDI r3,r3,1
  ADDI r4,r4,1
  SUB r5,r5,r13
  JMP @cmp100
cmp_done:
  RET

fail:
  MOVI r1,70
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

.include "acpi_fixture.nas"

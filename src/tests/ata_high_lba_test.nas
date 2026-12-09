; ata_high_lba_test.nas - read a sector above 4 GiB through ATA PIO.
;
; Proves the storage path addresses >4 GiB with the one-sector RAM window;
; a frontier model store streams weights this way instead of mapping them.
.org 0
JMP @main
.org 0x1000
.include "../lib/ata.nas"

.equ LBA  0x81B320          ; 8,500,000 * 512 = 4,352,000,000 (> 4 GiB)
.equ VAL  0xA5C3E1F0

main:
  MOVI r13,1
  LA r14,0x100000
  LA r1,#LBA
  LA r2,0x10000
  CALL @ata_read28
  CMP r1,r0
  JMP[EQ] @fail
  LA r3,0x10000
  LD r4,r3,0
  LA r5,#VAL
  CMP r4,r5
  JMP[NE] @fail
  ADDI r3,r3,127
  LD r4,r3,0
  CMP r4,r5
  JMP[NE] @fail
  MOVI r1,80
  PUTC r1
  MOVI r1,65
  PUTC r1
  MOVI r1,83
  PUTC r1
  MOVI r1,83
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

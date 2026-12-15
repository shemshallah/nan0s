; nasm0_cli_run.nas - --load-bytes front end for the NaN-native assembler.
;
; Source text at byte 0x400000 is copied as packed 4-chars/word to word
; 0x180000.  Expected nmk-compatible .nan text at byte 0x2000000 is parsed
; by nanrun_load to canonical words at word 0x600000.  The assembler emits
; at word 0x200000 with labels at 0x400000; every payload/class is compared.
.org 0
JMP @main
.org 0x1000
.include "../prog/nasm.nas"
.include "../lib/nanrun.nas"

main:
  MOVI r13,1
  LA r14,0x100000

  ; source bytes -> packed source words (byte-copy preserves 4/word order)
  LA r1,0x400000
  LA r2,0x600000
ncr_pack:
  LDB r3,r1,0
  STB r3,r2,0
  ADDI r1,r1,1
  ADDI r2,r2,1
  CMP r3,r0
  JMP[NE] @ncr_pack

  LA r1,0x180000
  ST r1,r0,#V_SRCB
  LA r1,0x200000
  ST r1,r0,#V_OUTB
  LA r1,0x400000
  ST r1,r0,#V_LABB
  ST r0,r0,#V_EXPB
  ST r0,r0,#V_EXPCB
  ST r0,r0,#V_ERR
  ST r0,r0,#V_MIRR
  ST r0,r0,#V_NLAB
  MOVI r1,1
  ST r1,r0,#V_PASS
  CALL @run
  MOVI r1,2
  ST r1,r0,#V_PASS
  CALL @run
  LD r1,r0,#V_ERR
  CMP r1,r0
  JMP[NE] @fail

  ; expected .nan text -> canonical words at 0x600000
  LA r1,0x2000000
  CALL @ncr_scan
  ADD r2,r1,r0
  CMP r2,r0
  JMP[EQ] @fail
  LA r1,0x2000000
  LA r3,0x1800000
  LA r4,0x100000
  CALL @nanrun_load
  CMP r2,r0
  JMP[NE] @fail
  LD r2,r0,#V_IDX
  CMP r1,r2
  JMP[NE] @fail

  MOVI r6,0
ncr_cmp:
  LD r2,r0,#V_IDX
  CMP r6,r2
  JMP[GE] @ok
  LA r7,0x200000
  ADD r7,r7,r6
  LD r8,r7,0
  LDN r9,r7,0
  LA r10,0x600000
  ADD r10,r10,r6
  LD r11,r10,0
  LDN r12,r10,0
  CMP r8,r11
  JMP[NE] @fail
  CMP r9,r12
  JMP[NE] @fail
  ADDI r6,r6,1
  JMP @ncr_cmp

ok:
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

ncr_scan:
  ADD r2,r1,r0
ncs_l:
  LDB r3,r2,0
  CMP r3,r0
  JMP[EQ] @ncs_d
  ADDI r2,r2,1
  JMP @ncs_l
ncs_d:
  SUB r1,r2,r1
  RET

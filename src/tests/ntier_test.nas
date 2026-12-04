; ntier_test.nas - DRAM/CXL/PMEM/ACPI-reclaim tiering and demotion.
;
; The hand-built map has four 2 MiB ranges: DRAM tier 0, CXL tier 1, PMEM
; tier 2, and ACPI reclaim (kind 2) tier 3.  Four per-tier heaps receive only
; their own range; a fifth default heap receives all kind-0 ranges and no
; reclaim.  A 2 MiB DRAM page with a 64-byte pattern is demoted through CXL,
; PMEM and reclaim; every step must copy the pattern, free the source page and
; allocate the destination page.

.org 0
JMP @main

.include "../lib/ntier.nas"

.equ NUMACTX 0x9000
.equ STAT    0x9010
.equ EXP     0x9020
.equ H0      0x9100
.equ D0      0x9200
.equ L0      0x9300
.equ H1      0x9400
.equ D1      0x9500
.equ L1      0x9600
.equ H2      0x9700
.equ D2      0x9800
.equ L2      0x9900
.equ H3      0x9A00
.equ D3      0x9B00
.equ L3      0x9C00
.equ H4      0x9D00
.equ D4      0x9E00
.equ L4      0x9F00
.equ OUT     0xA000

tier_map:
.word 0x4E554D41, 1, 4, 1, 1, 0, 0, 0
.word 0x00200000, 0, 0x00200000, 0, 0, 0, 0, 0
.word 0x00600000, 0, 0x00200000, 0, 0, 0, 1, 0
.word 0x00A00000, 0, 0x00200000, 0, 0, 0, 2, 0
.word 0x00E00000, 0, 0x00200000, 0, 2, 0, 3, 0
.word 0, 0, 0, 1
.word 0, 0x00600000, 0, 1

main:
  MOVI r13,1
  MOVI r14,0x6000
  LA r1,@tier_map
  LA r2,#NUMACTX
  CALL @nnuma_init
  CMP r1,r0
  JMP[NE] @die
  LA r1,#NUMACTX
  CALL @nnuma_verify
  CMP r1,r0
  JMP[NE] @die

  LA r1,#NUMACTX
  MOVI r2,0
  CALL @nnuma_range_tier
  MOVI r2,0
  CALL @t_eq
  LA r1,#NUMACTX
  MOVI r2,1
  CALL @nnuma_range_tier
  MOVI r2,1
  CALL @t_eq
  LA r1,#NUMACTX
  MOVI r2,2
  CALL @nnuma_range_tier
  MOVI r2,2
  CALL @t_eq
  LA r1,#NUMACTX
  MOVI r2,3
  CALL @nnuma_range_tier
  MOVI r2,3
  CALL @t_eq

  ; five heaps, 32 descriptors each, one node, three size classes
  LA r1,#H0
  LA r2,#D0
  MOVI r3,32
  LA r4,#L0
  MOVI r5,3
  MOVI r6,1
  CALL @nheap_init
  LA r1,#H1
  LA r2,#D1
  MOVI r3,32
  LA r4,#L1
  MOVI r5,3
  MOVI r6,1
  CALL @nheap_init
  LA r1,#H2
  LA r2,#D2
  MOVI r3,32
  LA r4,#L2
  MOVI r5,3
  MOVI r6,1
  CALL @nheap_init
  LA r1,#H3
  LA r2,#D3
  MOVI r3,32
  LA r4,#L3
  MOVI r5,3
  MOVI r6,1
  CALL @nheap_init
  LA r1,#H4
  LA r2,#D4
  MOVI r3,32
  LA r4,#L4
  MOVI r5,3
  MOVI r6,1
  CALL @nheap_init

  LA r1,#NUMACTX
  LA r2,#H0
  MOVI r3,0
  CALL @nnuma_heap_add_tier
  CMP r1,r0
  JMP[NE] @die
  LA r1,#NUMACTX
  LA r2,#H1
  MOVI r3,1
  CALL @nnuma_heap_add_tier
  CMP r1,r0
  JMP[NE] @die
  LA r1,#NUMACTX
  LA r2,#H2
  MOVI r3,2
  CALL @nnuma_heap_add_tier
  CMP r1,r0
  JMP[NE] @die
  LA r1,#NUMACTX
  LA r2,#H3
  MOVI r3,3
  CALL @nnuma_heap_add_tier
  CMP r1,r0
  JMP[NE] @die
  LA r1,#NUMACTX
  LA r2,#H4
  CALL @nnuma_heap_add
  CMP r1,r0
  JMP[NE] @die

  ; each tier has exactly one 2 MiB page; the default heap has all three
  ; kind-0 tiers (DRAM+CXL+PMEM) and no reclaim
  LA r1,#H0
  MOVI r2,0
  MOVI r3,1
  MOVI r4,1
  MOVI r5,1
  CALL @t_stat
  LA r1,#H1
  MOVI r2,0
  MOVI r3,1
  MOVI r4,1
  MOVI r5,1
  CALL @t_stat
  LA r1,#H2
  MOVI r2,0
  MOVI r3,1
  MOVI r4,1
  MOVI r5,1
  CALL @t_stat
  LA r1,#H3
  MOVI r2,0
  MOVI r3,1
  MOVI r4,1
  MOVI r5,1
  CALL @t_stat
  LA r1,#H4
  MOVI r2,0
  MOVI r3,1
  MOVI r4,3
  MOVI r5,3
  CALL @t_stat

  ; allocate the DRAM 2 MiB page and write a 64-byte pattern
  LA r1,#H0
  MOVI r2,0
  MOVI r3,1
  MOVI r4,1
  MOVI r5,0
  LA r6,#OUT
  CALL @nheap_alloc
  CMP r1,r0
  JMP[NE] @die
  LA r1,#OUT
  LD r1,r1,0
  LA r2,0x00200000
  CALL @t_eq
  LA r1,#OUT
  LD r1,r1,0
  MOVI r10,0
nwrite:
  MOVI r2,64
  CMP r10,r2
  JMP[GE] @nwrite_done
  ADDI r3,r10,1
  ADD r4,r1,r10
  STB r3,r4,0
  ADDI r10,r10,1
  JMP @nwrite
nwrite_done:

  ; DRAM -> CXL
  LA r1,#H0
  LA r2,#H1
  LA r3,#OUT
  LD r3,r3,0
  MOVI r4,0
  LA r5,#OUT
  CALL @ntier_demote
  CMP r1,r0
  JMP[NE] @die
  LA r1,#OUT
  LD r1,r1,0
  LA r2,0x00600000
  CALL @t_eq
  CALL @check_pattern

  ; CXL -> PMEM
  LA r1,#H1
  LA r2,#H2
  LA r3,#OUT
  LD r3,r3,0
  MOVI r4,0
  LA r5,#OUT
  CALL @ntier_demote
  CMP r1,r0
  JMP[NE] @die
  LA r1,#OUT
  LD r1,r1,0
  LA r2,0x00A00000
  CALL @t_eq
  CALL @check_pattern

  ; PMEM -> ACPI reclaim
  LA r1,#H2
  LA r2,#H3
  LA r3,#OUT
  LD r3,r3,0
  MOVI r4,0
  LA r5,#OUT
  CALL @ntier_demote
  CMP r1,r0
  JMP[NE] @die
  LA r1,#OUT
  LD r1,r1,0
  LA r2,0x00E00000
  CALL @t_eq
  CALL @check_pattern

  ; sources are free again; reclaim now holds the page
  LA r1,#H0
  MOVI r2,0
  MOVI r3,1
  MOVI r4,1
  MOVI r5,1
  CALL @t_stat
  LA r1,#H1
  MOVI r2,0
  MOVI r3,1
  MOVI r4,1
  MOVI r5,1
  CALL @t_stat
  LA r1,#H2
  MOVI r2,0
  MOVI r3,1
  MOVI r4,1
  MOVI r5,1
  CALL @t_stat
  LA r1,#H3
  MOVI r2,0
  MOVI r3,1
  MOVI r4,0
  MOVI r5,0
  CALL @t_stat

  MOVI r1,79
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

; verify the 64-byte pattern at the current OUT base
check_pattern:
  ST r15,r14,0
  ADD r14,r14,r13
  LA r1,#OUT
  LD r1,r1,0
  MOVI r10,0
cp:
  MOVI r2,64
  CMP r10,r2
  JMP[GE] @cpd
  ADD r3,r1,r10
  LDB r4,r3,0
  ADDI r5,r10,1
  CMP r4,r5
  JMP[NE] @die
  ADDI r10,r10,1
  JMP @cp
cpd:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=heap r2=node r3=size r4=expected pages r5=expected extents
t_stat:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#EXP+2
  ST r2,r0,#EXP+3
  ST r3,r0,#EXP+4
  ST r4,r0,#EXP+0
  ST r5,r0,#EXP+1
  LA r4,#STAT
  CALL @nheap_stats
  CMP r1,r0
  JMP[NE] @die
  LA r6,#STAT
  LD r1,r6,0
  LD r2,r0,#EXP+0
  CALL @t_eq
  LD r1,r6,1
  MOVI r2,0
  CALL @t_eq
  LD r1,r6,2
  LD r2,r0,#EXP+1
  CALL @t_eq
  SUB r14,r14,r13
  LD r15,r14,0
  RET

t_eq:
  CMP r1,r2
  JMP[NE] @die
  RET

die:
  MOVI r1,70
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

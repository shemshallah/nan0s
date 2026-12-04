; nnuma_slit_test.nas - SLIT/HMAT import, distance API and remote fallback.
;
; Builds the nnuma table from the base E820/SRAT/MADT dump plus SLIT/HMAT
; tables, checks the base section is word-identical to nnuma_map.nas, checks
; the extension sections and APIs, and proves the nheap remote fallback:
; node 0 has exactly one 1 GiB page; after it is exhausted, the nearest-node
; hint picks node 2 and the allocation succeeds there.

.org 0
JMP @main

.include "../lib/nnuma_acpi.nas"
.include "nnuma_map.nas"

.equ ACPI_SCRATCH 0x3000
.equ ACPI_OUT     0x3800

ctx:
.word 0,0,0,0,0,0,0,0
hctx:
.word 0,0,0,0,0,0,0,0
hout:
.word 0,0,0,0
abuf:
.word 0,0
descs:
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
lists:
.word 0,0,0,0,0,0,0,0,0,0,0,0

main:
  MOVI r13,1
  MOVI r14,0x6000

  LA r1,@acpi_e820
  LA r2,@acpi_rsdp
  SHL r2,r2,2
  LA r3,#ACPI_OUT
  LA r4,#ACPI_SCRATCH
  MOVI r5,1024
  MOVI r6,4096
  CALL @nnuma_acpi_build
  CMP r1,r0
  JMP[NE] @die

  ; header: base counts plus extension flags/offsets
  LA r1,#ACPI_OUT
  LD r2,r1,0
  LA r3,0x4E554D41
  CMP r2,r3
  JMP[NE] @die
  LD r2,r1,1
  MOVI r3,1
  CMP r2,r3
  JMP[NE] @die
  LD r2,r1,2
  MOVI r3,8
  CMP r2,r3
  JMP[NE] @die
  LD r2,r1,3
  MOVI r3,5
  CMP r2,r3
  JMP[NE] @die
  LD r2,r1,4
  MOVI r3,2
  CMP r2,r3
  JMP[NE] @die
  LD r2,r1,5
  MOVI r3,3
  CMP r2,r3
  JMP[NE] @die
  LD r2,r1,6
  MOVI r3,100
  CMP r2,r3
  JMP[NE] @die
  LD r2,r1,7
  MOVI r3,110
  CMP r2,r3
  JMP[NE] @die

  ; base section words 8..99 must still equal the synthetic map
  LA r3,@map
  ADDI r3,r3,8
  LA r4,#ACPI_OUT
  ADDI r4,r4,8
  MOVI r5,92
cmp_base:
  CMP r5,r0
  JMP[EQ] @cmp_base_done
  LD r6,r3,0
  LD r7,r4,0
  CMP r6,r7
  JMP[NE] @die
  ADDI r3,r3,1
  ADDI r4,r4,1
  SUB r5,r5,r13
  JMP @cmp_base
cmp_base_done:

  ; the normal parser must accept the extended table
  LA r1,#ACPI_OUT
  LA r2,@ctx
  CALL @nnuma_init
  CMP r1,r0
  JMP[NE] @die
  LA r1,@ctx
  CALL @nnuma_verify
  CMP r1,r0
  JMP[NE] @die

  ; SLIT distances
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,0
  CALL @nnuma_distance
  MOVI r2,10
  CALL @t_eq
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,2
  CALL @nnuma_distance
  MOVI r2,20
  CALL @t_eq
  LA r1,@ctx
  MOVI r2,2
  MOVI r3,0
  CALL @nnuma_distance
  MOVI r2,20
  CALL @t_eq
  LA r1,@ctx
  MOVI r2,2
  MOVI r3,2
  CALL @nnuma_distance
  MOVI r2,10
  CALL @t_eq
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,1
  CALL @nnuma_distance
  MOVI r2,255
  CALL @t_eq
  ; out-of-range
  LA r1,@ctx
  MOVI r2,3
  MOVI r3,0
  CALL @nnuma_distance
  LA r2,0xFFFFFFFF
  CALL @t_eq

  ; HMAT: read latency/bandwidth win over later access entries
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,0
  LA r4,@hout
  CALL @nnuma_hmat_get
  CMP r1,r0
  JMP[NE] @die
  LA r1,@hout
  LD r1,r1,0
  MOVI r2,10000
  CALL @t_eq
  LA r1,@hout
  LD r1,r1,1
  MOVI r2,0
  CALL @t_eq
  LA r1,@hout
  LD r1,r1,2
  LA r2,0x19000
  CALL @t_eq
  LA r1,@hout
  LD r1,r1,3
  MOVI r2,0
  CALL @t_eq

  LA r1,@ctx
  MOVI r2,0
  MOVI r3,2
  LA r4,@hout
  CALL @nnuma_hmat_get
  CMP r1,r0
  JMP[NE] @die
  LA r1,@hout
  LD r1,r1,0
  MOVI r2,20000
  CALL @t_eq
  LA r1,@hout
  LD r1,r1,2
  LA r2,0xC800
  CALL @t_eq

  ; unreachable pair for the missing locality
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,1
  LA r4,@hout
  CALL @nnuma_hmat_get
  CMP r1,r0
  JMP[NE] @die
  LA r1,@hout
  LD r1,r1,0
  LA r2,0xFFFFFFFF
  CALL @t_eq
  LA r1,@hout
  LD r1,r1,1
  LA r2,0xFFFFFFFF
  CALL @t_eq
  LA r1,@hout
  LD r1,r1,2
  LA r2,0xFFFFFFFF
  CALL @t_eq
  LA r1,@hout
  LD r1,r1,3
  LA r2,0xFFFFFFFF
  CALL @t_eq

  ; affinity hints and nearest declared node
  LA r1,@ctx
  MOVI r2,0
  CALL @nnuma_node_cpu_mask
  MOVI r2,3
  CALL @t_eq
  LA r1,@ctx
  MOVI r2,2
  CALL @nnuma_node_cpu_mask
  MOVI r2,0x1C
  CALL @t_eq
  LA r1,@ctx
  MOVI r2,1
  CALL @nnuma_node_cpu_mask
  MOVI r2,0
  CALL @t_eq

  LA r1,@ctx
  MOVI r2,0
  MOVI r3,5
  MOVI r4,0
  CALL @nnuma_nearest
  MOVI r2,0
  CALL @t_eq
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,4
  MOVI r4,0
  CALL @nnuma_nearest
  MOVI r2,2
  CALL @t_eq
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,2
  MOVI r4,0
  CALL @nnuma_nearest
  LA r2,0xFFFFFFFF
  CALL @t_eq
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,6
  MOVI r4,0
  CALL @nnuma_nearest
  MOVI r2,2
  CALL @t_eq
  LA r1,@ctx
  MOVI r2,2
  MOVI r3,3
  MOVI r4,0
  CALL @nnuma_nearest
  MOVI r2,0
  CALL @t_eq

  ; nheap remote fallback
  LA r1,@hctx
  LA r2,@descs
  MOVI r3,64
  LA r4,@lists
  MOVI r5,12
  MOVI r6,4
  CALL @nheap_init
  LA r1,@ctx
  LA r2,@hctx
  CALL @nnuma_heap_add
  CMP r1,r0
  JMP[NE] @die

  LA r1,@hctx
  MOVI r2,0
  MOVI r3,2
  MOVI r4,1
  MOVI r5,0
  LA r6,@abuf
  CALL @nheap_alloc
  CMP r1,r0
  JMP[NE] @die
  ; node 0 has only one 1 GiB page; the second must fail
  LA r1,@hctx
  MOVI r2,0
  MOVI r3,2
  MOVI r4,1
  MOVI r5,0
  LA r6,@abuf
  CALL @nheap_alloc
  CMP r1,r0
  JMP[EQ] @die
  ; the hint says node 2; allocate the 1 GiB page there
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,4
  MOVI r4,0
  CALL @nnuma_nearest
  MOVI r2,2
  CALL @t_eq
  LA r1,@hctx
  MOVI r2,2
  MOVI r3,2
  MOVI r4,1
  MOVI r5,0
  LA r6,@abuf
  CALL @nheap_alloc
  CMP r1,r0
  JMP[NE] @die

  MOVI r1,79
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

; r1=actual r2=expected -> die on mismatch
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

.include "acpi_fixture_ext.nas"

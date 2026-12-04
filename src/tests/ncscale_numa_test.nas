; ncscale_numa_test.nas - sparse-node SRAT/SLIT dispatch preference.
;
; Eight cores carry sparse APIC ids and sparse node ids 0/2/5/7.  A 8x8
; distance matrix gives same-node 10 and asymmetric cross-node distances;
; unreachable pairs stay 255.  ncs_pick_ready must choose the nearest ready
; core (ties -> lowest index), and ncs_index_node must resolve APIC -> node.
;
; The gate emits exactly O.  A failure prints F and halts.

.org 0
JMP @main
.include "../lib/ncscale.nas"

.equ APIC_TAB 0x100000
.equ NODE_TAB 0x100100
.equ BAD_TAB  0x100200
.equ DIST     0x120000
.equ T_FADD   0x3FE000
.equ T_CAS    0x3FE001
.equ T_FENCE  0x3FE002
.equ NCORES   8

main:
  MOVI r13,1
  MOVI r14,0x7000
  LA r1,0x3FE000
  ST r0,r1,0
  ST r0,r1,1
  ST r0,r1,2

  ; ---- sparse APIC ids in an NCS1 topology table
  LA r1,#APIC_TAB
  LA r2,#NCS_MAGIC
  ST r2,r1,0
  MOVI r2,1
  ST r2,r1,1
  MOVI r2,#NCORES
  ST r2,r1,2
  ST r0,r1,3
  MOVI r2,0x10
  ST r2,r1,4
  MOVI r2,0x20
  ST r2,r1,5
  MOVI r2,0x40
  ST r2,r1,6
  MOVI r2,0x80
  ST r2,r1,7
  MOVI r2,0x100
  ST r2,r1,8
  MOVI r2,0x200
  ST r2,r1,9
  MOVI r2,0x400
  ST r2,r1,10
  MOVI r2,0x800
  ST r2,r1,11

  ; ---- sparse nodes 0,0,2,2,5,5,7,7
  LA r1,#NODE_TAB
  ST r0,r1,0
  ST r0,r1,1
  MOVI r2,2
  ST r2,r1,2
  ST r2,r1,3
  MOVI r2,5
  ST r2,r1,4
  ST r2,r1,5
  MOVI r2,7
  ST r2,r1,6
  ST r2,r1,7

  ; ---- distance matrix: 255 everywhere, then the reachable pairs
  LA r1,#DIST
  MOVI r2,255
  MOVI r3,0
dist_fill:
  MOVI r4,64
  CMP r3,r4
  JMP[GE] @dist_pairs
  ST r2,r1,0
  ADDI r1,r1,1
  ADDI r3,r3,1
  JMP @dist_fill
dist_pairs:
  LA r1,#DIST
  MOVI r2,10
  ST r2,r1,0
  MOVI r2,12
  ST r2,r1,2
  MOVI r2,20
  ST r2,r1,5
  MOVI r2,30
  ST r2,r1,7
  MOVI r2,12
  ST r2,r1,16
  MOVI r2,10
  ST r2,r1,18
  MOVI r2,15
  ST r2,r1,21
  MOVI r2,25
  ST r2,r1,23
  MOVI r2,20
  ST r2,r1,40
  MOVI r2,15
  ST r2,r1,42
  MOVI r2,10
  ST r2,r1,45
  MOVI r2,18
  ST r2,r1,47
  MOVI r2,30
  ST r2,r1,56
  MOVI r2,25
  ST r2,r1,58
  MOVI r2,18
  ST r2,r1,61
  MOVI r2,10
  ST r2,r1,63

  ; ---- initialize with SRAT node and SLIT distance hints
  MOVI r1,0
  LA r2,#APIC_TAB
  LA r3,#NODE_TAB
  LA r4,#DIST
  MOVI r5,#NCORES
  CALL @ncs_init_numa
  CMP r1,r0
  JMP[NE] @fail
  LA r1,#NCS_CTX
  LD r1,r1,1
  MOVI r2,#NCORES
  CMP r1,r2
  JMP[NE] @fail

  ; ---- APIC -> node lookup
  MOVI r1,0x10
  CALL @ncs_index_node
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,0x40
  CALL @ncs_index_node
  MOVI r2,2
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,0x200
  CALL @ncs_index_node
  MOVI r2,5
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,0x800
  CALL @ncs_index_node
  MOVI r2,7
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,0x999
  CALL @ncs_index_node
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[NE] @fail

  ; ---- all online, ready cores 1 (node0), 5 (node5), 7 (node7)
  MOVI r10,0
on_loop:
  MOVI r4,#NCORES
  CMP r10,r4
  JMP[GE] @on_done
  ADD r1,r10,r0
  CALL @ncs_online_set
  CMP r1,r0
  JMP[NE] @fail
  ADDI r10,r10,1
  JMP @on_loop
on_done:
  MOVI r1,1
  CALL @ncs_ready_set
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,5
  CALL @ncs_ready_set
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,7
  CALL @ncs_ready_set
  CMP r1,r0
  JMP[NE] @fail

  ; ---- nearest ready core by node distance
  MOVI r1,0
  CALL @ncs_pick_ready
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,2
  CALL @ncs_pick_ready
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,5
  CALL @ncs_pick_ready
  MOVI r2,5
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,7
  CALL @ncs_pick_ready
  MOVI r2,7
  CMP r1,r2
  JMP[NE] @fail

  ; ---- drop the local core and re-pick from the next node
  MOVI r1,1
  CALL @ncs_ready_clear
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,2
  CALL @ncs_pick_ready
  MOVI r2,5
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,5
  CALL @ncs_ready_clear
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,2
  CALL @ncs_pick_ready
  MOVI r2,7
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,7
  CALL @ncs_ready_clear
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,5
  CALL @ncs_pick_ready
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[NE] @fail

  ; ---- a node id beyond the matrix is rejected at init
  LA r1,#BAD_TAB
  ST r0,r1,0
  ST r0,r1,1
  MOVI r2,2
  ST r2,r1,2
  ST r2,r1,3
  MOVI r2,5
  ST r2,r1,4
  ST r2,r1,5
  MOVI r2,7
  ST r2,r1,6
  MOVI r2,9
  ST r2,r1,7
  MOVI r1,0
  LA r2,#APIC_TAB
  LA r3,#BAD_TAB
  LA r4,#DIST
  MOVI r5,#NCORES
  CALL @ncs_init_numa
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[NE] @fail

  MOVI r1,79
  PUTC r1
  HALT

fail:
  MOVI r1,70
  PUTC r1
  HALT

; ------------------------------------------------- test nansmp atomic seam
nsp_fetch_add:
  LD r3,r1,0
  ADD r4,r3,r2
  ST r4,r1,0
  LA r5,0x3FE000
  LD r4,r5,0
  ADDI r4,r4,1
  ST r4,r5,0
  ADD r1,r3,r0
  RET
nsp_cas:
  LD r4,r1,0
  CMP r4,r2
  JMP[NE] @stub_cas_no
  ST r3,r1,0
stub_cas_no:
  LA r5,0x3FE001
  LD r3,r5,0
  ADDI r3,r3,1
  ST r3,r5,0
  ADD r1,r4,r0
  RET
nsp_fence:
  LA r2,0x3FE002
  LD r3,r2,0
  ADDI r3,r3,1
  ST r3,r2,0
  MOVI r1,0
  RET

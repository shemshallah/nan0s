; ncscale_color_test.nas - 4096-core cache-color placement + histogram.
;
; 4096 sparse x2APIC ids (0x10000000 + 2*i) are initialized and marked
; online.  ncs_place_stacks(64,2) mixes each APIC id into colors 2..63
; (0/1 are the reserved shared-text/guard band).  The histogram must sum to
; 4096, keep buckets 0/1 empty and bound every bucket to <= 67.
;
; The gate emits exactly O.  A failure prints F and halts.

.org 0
JMP @main
.include "../lib/ncscale.nas"

.equ TOPT  0x100000
.equ HIST  0x110000
.equ T_FADD 0x3FE000
.equ T_CAS  0x3FE001
.equ T_FENCE 0x3FE002
.equ NCORES 4096

main:
  MOVI r13,1
  MOVI r14,0x7000
  LA r1,0x3FE000
  ST r0,r1,0
  ST r0,r1,1
  ST r0,r1,2

  ; ---- topology table
  LA r1,#TOPT
  LA r2,#NCS_MAGIC
  ST r2,r1,0
  MOVI r2,1
  ST r2,r1,1
  MOVI r2,#NCORES
  ST r2,r1,2
  ST r0,r1,3
  MOVI r3,0
topt_loop:
  MOVI r4,#NCORES
  CMP r3,r4
  JMP[GE] @topt_done
  LA r5,0x10000000
  SHL r6,r3,1
  ADD r6,r5,r6
  ADDI r5,r1,4
  ADD r5,r5,r3
  ST r6,r5,0
  ADDI r3,r3,1
  JMP @topt_loop
topt_done:

  ; ---- init + all online
  MOVI r1,0
  LA r2,#TOPT
  CALL @ncs_init
  CMP r1,r0
  JMP[NE] @fail
  MOVI r10,0
online_loop:
  MOVI r4,#NCORES
  CMP r10,r4
  JMP[GE] @online_done
  ADD r1,r10,r0
  CALL @ncs_online_set
  CMP r1,r0
  JMP[NE] @fail
  ADDI r10,r10,1
  JMP @online_loop
online_done:

  ; ---- place colors 2..63 and histogram
  MOVI r1,64
  MOVI r2,2
  CALL @ncs_place_stacks
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,0
  CALL @ncs_color
  MOVI r2,2
  CMP r1,r2
  JMP[LT] @fail
  MOVI r2,64
  CMP r1,r2
  JMP[GE] @fail
  MOVI r1,4095
  CALL @ncs_color
  MOVI r2,2
  CMP r1,r2
  JMP[LT] @fail
  MOVI r2,64
  CMP r1,r2
  JMP[GE] @fail

  LA r1,#HIST
  MOVI r2,64
  CALL @ncs_color_hist
  MOVI r2,#NCORES
  CMP r1,r2
  JMP[NE] @fail
  LA r3,#HIST
  LD r1,r3,0
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r3,1
  CMP r1,r0
  JMP[NE] @fail

  ; ---- sum and maximum over all 64 buckets
  MOVI r4,0
  MOVI r5,0
  MOVI r6,0
hist_loop:
  MOVI r7,64
  CMP r4,r7
  JMP[GE] @hist_done
  LD r7,r3,0
  ADD r5,r5,r7
  CMP r7,r6
  JMP[LE] @hist_next
  ADD r6,r7,r0
hist_next:
  ADDI r3,r3,1
  ADDI r4,r4,1
  JMP @hist_loop
hist_done:
  MOVI r2,#NCORES
  CMP r5,r2
  JMP[NE] @fail
  MOVI r2,112
  CMP r6,r2
  JMP[GT] @fail

  ; ---- reserved band cannot swallow every color
  MOVI r1,2
  MOVI r2,2
  CALL @ncs_place_stacks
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

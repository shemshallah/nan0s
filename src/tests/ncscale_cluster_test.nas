; ncscale_cluster_test.nas - MADT type 9 cluster/package + 4096-core histogram.
;
; Builds a 4096-entry x2APIC MADT (ids 0..4095), a matching ncscale topology
; table, initializes all 4096 records and marks them online.  The MADT parser
; derives cluster = id >> 8 (16 clusters) and package = id >> 10 (4 packages)
; and stores both in the NanCore record.  The histogram must show 256 cores
; per cluster.
;
; The gate emits exactly O.  A failure prints F and halts.

.org 0
JMP @main
.include "../lib/ncscale.nas"

.equ TOPT    0x100000
.equ HIST    0x102000
.equ MADT    0x200000
.equ T_FADD  0x3FE000
.equ T_CAS   0x3FE001
.equ T_FENCE 0x3FE002
.equ NCORES  4096

main:
  MOVI r13,1
  MOVI r14,0x7000
  LA r1,0x3FE000
  ST r0,r1,0
  ST r0,r1,1
  ST r0,r1,2

  ; ---- topology table: magic/version/count/flags/ids 0..4095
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
  ADDI r4,r1,4
  ADD r4,r4,r3
  ST r3,r4,0
  ADDI r3,r3,1
  JMP @topt_loop
topt_done:

  ; ---- MADT header: "APIC", length 44 + 4096*16, revision 1
  LA r4,#MADT
  MOVI r5,65
  STB r5,r4,0
  MOVI r5,80
  STB r5,r4,1
  MOVI r5,73
  STB r5,r4,2
  MOVI r5,67
  STB r5,r4,3
  MOVI r5,0x2C
  STB r5,r4,4
  MOVI r5,0
  STB r5,r4,5
  MOVI r5,1
  STB r5,r4,6
  MOVI r5,0
  STB r5,r4,7
  MOVI r5,1
  STB r5,r4,8
  STB r0,r4,9
  MOVI r5,0xE0
  STB r5,r4,37
  MOVI r5,0xFE
  STB r5,r4,39
  MOVI r5,1
  STB r5,r4,40

  ; ---- entries: type 9, length 16, x2APIC id = i, flags 1, UID = i
  MOVI r3,0
madt_loop:
  MOVI r4,#NCORES
  CMP r3,r4
  JMP[GE] @madt_done
  SHL r5,r3,4
  LA r4,#MADT
  ADDI r4,r4,44
  ADD r4,r4,r5
  MOVI r5,9
  STB r5,r4,0
  MOVI r5,16
  STB r5,r4,1
  STB r0,r4,2
  STB r0,r4,3
  MOVI r5,255
  BOOL.8 r6,r3,r5
  STB r6,r4,4
  SHR r6,r3,8
  BOOL.8 r6,r6,r5
  STB r6,r4,5
  STB r0,r4,6
  STB r0,r4,7
  MOVI r5,1
  STB r5,r4,8
  STB r0,r4,9
  STB r0,r4,10
  STB r0,r4,11
  MOVI r5,255
  BOOL.8 r6,r3,r5
  STB r6,r4,12
  SHR r6,r3,8
  BOOL.8 r6,r6,r5
  STB r6,r4,13
  STB r0,r4,14
  STB r0,r4,15
  ADDI r3,r3,1
  JMP @madt_loop
madt_done:

  ; ---- init 4096 records, mark all online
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
  LA r1,#NCS_CTX
  LD r1,r1,1
  MOVI r2,#NCORES
  CMP r1,r2
  JMP[NE] @fail
  CALL @ncs_online_count
  MOVI r2,#NCORES
  CMP r1,r2
  JMP[NE] @fail

  ; ---- parse the MADT and fill cluster/package in the records
  LA r1,#MADT
  MOVI r2,8
  MOVI r3,10
  CALL @ncs_madt_cluster
  MOVI r2,#NCORES
  CMP r1,r2
  JMP[NE] @fail

  ; ---- spot-check cluster/package
  MOVI r1,0
  LA r2,0x103000
  CALL @ncs_cluster
  CMP r1,r0
  JMP[NE] @fail
  LA r3,0x103000
  LD r1,r3,0
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r3,1
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,256
  LA r2,0x103000
  CALL @ncs_cluster
  CMP r1,r0
  JMP[NE] @fail
  LA r3,0x103000
  LD r1,r3,0
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,1024
  LA r2,0x103000
  CALL @ncs_cluster
  CMP r1,r0
  JMP[NE] @fail
  LA r3,0x103000
  LD r1,r3,0
  MOVI r2,4
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r3,1
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  MOVI r1,4095
  LA r2,0x103000
  CALL @ncs_cluster
  CMP r1,r0
  JMP[NE] @fail
  LA r3,0x103000
  LD r1,r3,0
  MOVI r2,15
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r3,1
  MOVI r2,3
  CMP r1,r2
  JMP[NE] @fail

  ; ---- 4096-core histogram: 16 clusters x 256 cores
  LA r1,#HIST
  MOVI r2,16
  CALL @ncs_cluster_hist
  MOVI r2,#NCORES
  CMP r1,r2
  JMP[NE] @fail
  LA r3,#HIST
  LD r1,r3,0
  MOVI r2,256
  CMP r1,r2
  JMP[NE] @fail
  LA r3,#HIST
  ADDI r3,r3,15
  LD r1,r3,0
  MOVI r2,256
  CMP r1,r2
  JMP[NE] @fail
  LA r3,#HIST
  MOVI r4,0
  MOVI r5,0
hist_sum:
  MOVI r6,16
  CMP r4,r6
  JMP[GE] @hist_done
  LD r6,r3,0
  ADD r5,r5,r6
  ADDI r3,r3,1
  ADDI r4,r4,1
  JMP @hist_sum
hist_done:
  MOVI r2,#NCORES
  CMP r5,r2
  JMP[NE] @fail

  ; ---- claim: 4096 cores, first claimant wins, second loses
  MOVI r10,0
claim1_loop:
  MOVI r4,#NCORES
  CMP r10,r4
  JMP[GE] @claim1_done
  ADD r1,r10,r0
  CALL @ncs_ready_set
  CMP r1,r0
  JMP[NE] @fail
  ADD r1,r10,r0
  CALL @ncs_claim
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  ADD r1,r10,r0
  CALL @ncs_claim
  CMP r1,r0
  JMP[NE] @fail
  ADDI r10,r10,1
  JMP @claim1_loop
claim1_done:
  CALL @ncs_ready_count
  CMP r1,r0
  JMP[NE] @fail

  ; ---- second pass: exactly one winner per core
  MOVI r10,0
  MOVI r11,0
claim2_loop:
  MOVI r4,#NCORES
  CMP r10,r4
  JMP[GE] @claim2_done
  ADD r1,r10,r0
  CALL @ncs_ready_set
  CMP r1,r0
  JMP[NE] @fail
  ADD r1,r10,r0
  CALL @ncs_claim
  ADD r11,r11,r1
  ADDI r10,r10,1
  JMP @claim2_loop
claim2_done:
  MOVI r2,#NCORES
  CMP r11,r2
  JMP[NE] @fail
  CALL @ncs_ready_count
  CMP r1,r0
  JMP[NE] @fail
  LA r1,0x3FE001
  LD r1,r1,0
  CMP r1,r0
  JMP[EQ] @fail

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

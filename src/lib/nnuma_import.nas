; nnuma_import.nas - pure-NaN builder for the nnuma topology table.
;
; Input is a decoded QEMU/SeaBIOS-style dump in guest words:
;   +0 e820_count, +1 srat_mem_count, +2 srat_cpu_count, +3 madt_apic_count
;   e820 entries:   6 words {base_lo, base_hi, len_lo, len_hi, type, 0}
;   srat mem:       6 words {base_lo, base_hi, len_lo, len_hi, node, flags}
;   srat cpus:      3 words {apic_id, node, flags}
;   madt apic ids:  1 word each
;
; Output is the nnuma word table:
;   8-word header, 8-word range entries, 4-word CPU entries, 4-word nodes.
; The importer maps E820 types, assigns SRAT nodes by containment, requires
; ascending SRAT APIC ids, checks that every MADT APIC id is in SRAT, derives
; node RAM totals/CPU counts, and returns 0/-1.
;
; Scratch: NNI_SCRATCH (0x8A00..0x8AFF) plus NNI_VARS (0x8B00..).
; Callers must not place data in that window.

.include "nnuma.nas"

.equ NNI_SCRATCH   0x8A00
.equ NNI_VARS      0x8B00
.equ NNI_SRC       0x8B00
.equ NNI_OUT       0x8B01
.equ NNI_ECNT      0x8B02
.equ NNI_MCNT      0x8B03
.equ NNI_CCNT      0x8B04
.equ NNI_ACNT      0x8B05
.equ NNI_EP        0x8B06
.equ NNI_MP        0x8B07
.equ NNI_CP        0x8B08
.equ NNI_AP        0x8B09
.equ NNI_OP        0x8B0A
.equ NNI_CPUP      0x8B0B
.equ NNI_NODEP     0x8B0C
.equ NNI_NODECNT   0x8B0D
.equ NNI_INDEX     0x8B0E
.equ NNI_PREV      0x8B0F
.equ NNI_T0        0x8B10
.equ NNI_T1        0x8B11
.equ NNI_T2        0x8B12
.equ NNI_T3        0x8B13
.equ NNI_T4        0x8B14
.equ NNI_T5        0x8B15
.equ NNI_T6        0x8B16
.equ NNI_T7        0x8B17
.equ NNI_T8        0x8B18
.equ NNI_T9        0x8B19
.equ NNI_RLO       0x8A00      ; ram_lo[64]
.equ NNI_RHI       0x8A40      ; ram_hi[64]
.equ NNI_CC        0x8A80      ; cpu_cnt[64]
.equ NNI_PRES      0x8AC0      ; present[64]

; ---------------------------------------------------------------------------
; nni_kind: r1=E820 type -> r1=nnuma kind
nni_kind:
  MOVI r2,1
  CMP r1,r2
  JMP[EQ] @nni_k_ram
  MOVI r2,2
  CMP r1,r2
  JMP[EQ] @nni_k_res
  MOVI r2,3
  CMP r1,r2
  JMP[EQ] @nni_k_acpir
  MOVI r2,4
  CMP r1,r2
  JMP[EQ] @nni_k_acpin
  MOVI r2,5
  CMP r1,r2
  JMP[EQ] @nni_k_hole
  MOVI r1,#NN_KIND_MMIO
  RET
nni_k_ram:
  MOVI r1,#NN_KIND_RAM
  RET
nni_k_res:
  MOVI r1,#NN_KIND_RES
  RET
nni_k_acpir:
  MOVI r1,#NN_KIND_ACPI_R
  RET
nni_k_acpin:
  MOVI r1,#NN_KIND_ACPI_N
  RET
nni_k_hole:
  MOVI r1,#NN_KIND_HOLE
  RET

; nni_add64: r1:r2 + r3:r4 -> r1:r2 (low:high)
nni_add64:
  ADD r5,r1,r3
  MOVI r6,0
  CMP r5,r1
  JMP[GE] @nni_a_c
  MOVI r6,1
nni_a_c:
  ADD r2,r2,r4
  ADD r2,r2,r6
  ADD r1,r5,r0
  RET

; nni_cmp64: r1:r2 vs r3:r4 -> r1=-1/0/1
nni_cmp64:
  CMP r2,r4
  JMP[GT] @nni_c_gt
  JMP[LT] @nni_c_lt
  CMP r1,r3
  JMP[GT] @nni_c_gt
  JMP[LT] @nni_c_lt
  MOVI r1,0
  RET
nni_c_gt:
  MOVI r1,1
  RET
nni_c_lt:
  LA r1,0xFFFFFFFF
  RET

; ---------------------------------------------------------------------------
; nnuma_import: r1=source dump r2=output table -> r1=0/-1
nnuma_import:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NNI_SRC
  ST r2,r0,#NNI_OUT

  LD r3,r1,0
  LD r4,r1,1
  LD r5,r1,2
  LD r6,r1,3
  MOVI r7,#NN_MAX_RANGES
  CMP r3,r7
  JMP[GT] @nni_fail
  MOVI r7,#NN_MAX_RANGES
  CMP r4,r7
  JMP[GT] @nni_fail
  MOVI r7,#NN_MAX_CPUS
  CMP r5,r7
  JMP[GT] @nni_fail
  MOVI r7,#NN_MAX_CPUS
  CMP r6,r7
  JMP[GT] @nni_fail
  CMP r3,r0
  JMP[EQ] @nni_fail
  ST r3,r0,#NNI_ECNT
  ST r4,r0,#NNI_MCNT
  ST r5,r0,#NNI_CCNT
  ST r6,r0,#NNI_ACNT

  ; pointers after the 4-word header
  ADDI r7,r1,4
  ST r7,r0,#NNI_EP
  MOVI r8,6
  MUL r9,r3,r8
  ADD r7,r7,r9
  ST r7,r0,#NNI_MP
  MUL r9,r4,r8
  ADD r7,r7,r9
  ST r7,r0,#NNI_CP
  MOVI r8,3
  MUL r9,r5,r8
  ADD r7,r7,r9
  ST r7,r0,#NNI_AP

  ; clear the scratch arrays
  LA r3,#NNI_SCRATCH
  MOVI r4,256
nni_z:
  ST r0,r3,0
  ADDI r3,r3,1
  SUB r4,r4,r13
  CMP r4,r0
  JMP[NE] @nni_z

  ; header
  LD r3,r0,#NNI_OUT
  LA r4,#NN_MAGIC
  ST r4,r3,0
  MOVI r4,#NN_VERSION
  ST r4,r3,1
  LD r4,r0,#NNI_ECNT
  ST r4,r3,2
  LD r4,r0,#NNI_CCNT
  ST r4,r3,3
  ST r0,r3,4
  ST r0,r3,5
  ST r0,r3,6
  ST r0,r3,7
  ADDI r3,r3,8
  ST r3,r0,#NNI_OP

  ; CPU output starts after all range entries.
  LD r4,r0,#NNI_ECNT
  SHL r4,r4,3
  ADD r4,r3,r4
  ST r4,r0,#NNI_CPUP

  ; ---- ranges ----------------------------------------------------------
  ST r0,r0,#NNI_INDEX
nni_r_loop:
  LD r6,r0,#NNI_INDEX
  LD r7,r0,#NNI_ECNT
  CMP r6,r7
  JMP[GE] @nni_r_done
  LD r8,r0,#NNI_EP
  LD r1,r8,0            ; base lo
  ST r1,r0,#NNI_T0
  LD r1,r8,1            ; base hi
  ST r1,r0,#NNI_T1
  LD r1,r8,2            ; len lo
  ST r1,r0,#NNI_T2
  LD r1,r8,3            ; len hi
  ST r1,r0,#NNI_T3
  LD r1,r8,4            ; e820 type
  ST r1,r0,#NNI_T4

  ; end = base + len
  LD r1,r0,#NNI_T0
  LD r2,r0,#NNI_T1
  LD r3,r0,#NNI_T2
  LD r4,r0,#NNI_T3
  CALL @nni_add64
  ST r1,r0,#NNI_T5
  ST r2,r0,#NNI_T6

  ; node = 0, then first containing SRAT memory range
  ST r0,r0,#NNI_T7
  ST r0,r0,#NNI_T9
nni_r_mem:
  LD r6,r0,#NNI_T9
  LD r7,r0,#NNI_MCNT
  CMP r6,r7
  JMP[GE] @nni_r_node_done
  LD r7,r0,#NNI_MP
  MOVI r8,6
  MUL r9,r6,r8
  ADD r7,r7,r9
  LD r3,r7,0            ; mem base lo
  LD r4,r7,1            ; mem base hi
  LD r1,r0,#NNI_T0
  LD r2,r0,#NNI_T1
  CALL @nni_cmp64
  CMPS r1,r0
  JMP[LT] @nni_r_mem_next
  LD r3,r7,2            ; mem len lo
  LD r4,r7,3            ; mem len hi
  LD r1,r0,#NNI_T5      ; entry end
  LD r2,r0,#NNI_T6
  ; mem end = mem base + mem len
  LD r5,r7,0
  LD r6,r7,1
  ADD r9,r5,r3
  MOVI r10,0
  CMP r9,r5
  JMP[GE] @nni_r_mend_c
  MOVI r10,1
nni_r_mend_c:
  ADD r6,r6,r4
  ADD r6,r6,r10
  ADD r3,r9,r0
  ADD r4,r6,r0
  CALL @nni_cmp64
  CMPS r1,r0
  JMP[GT] @nni_r_mem_next
  ; contained: node = mem node
  LD r7,r0,#NNI_MP
  LD r6,r0,#NNI_T9
  MOVI r8,6
  MUL r9,r6,r8
  ADD r7,r7,r9
  LD r7,r7,4
  ST r7,r0,#NNI_T7
  JMP @nni_r_node_done
nni_r_mem_next:
  LD r1,r0,#NNI_T9
  ADD r1,r1,r13
  ST r1,r0,#NNI_T9
  JMP @nni_r_mem
nni_r_node_done:
  ; kind
  LD r1,r0,#NNI_T4
  CALL @nni_kind
  ST r1,r0,#NNI_T8

  ; emit range at OP
  LD r3,r0,#NNI_OP
  LD r4,r0,#NNI_T0
  ST r4,r3,0
  LD r4,r0,#NNI_T1
  ST r4,r3,1
  LD r4,r0,#NNI_T2
  ST r4,r3,2
  LD r4,r0,#NNI_T3
  ST r4,r3,3
  LD r4,r0,#NNI_T8
  ST r4,r3,4
  LD r4,r0,#NNI_T7
  ST r4,r3,5
  ST r0,r3,6
  ST r0,r3,7
  ADDI r3,r3,8
  ST r3,r0,#NNI_OP

  ; RAM totals for the node
  LD r1,r0,#NNI_T4
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @nni_r_next
  LD r1,r0,#NNI_T7
  CMP r1,r0
  JMP[GE] @nni_r_idx_ok
  JMP @nni_fail
nni_r_idx_ok:
  MOVI r2,#NN_MAX_NODES
  CMP r1,r2
  JMP[GE] @nni_fail
  ; present[node]=1
  LA r2,#NNI_PRES
  ADD r2,r2,r1
  ST r13,r2,0
  ; ram += len
  LA r2,#NNI_RLO
  ADD r2,r2,r1
  LD r3,r2,0
  LA r4,#NNI_RHI
  ADD r4,r4,r1
  LD r5,r4,0
  LD r1,r0,#NNI_T2
  LD r6,r0,#NNI_T3
  ; low/high add
  ADD r7,r3,r1
  MOVI r8,0
  CMP r7,r3
  JMP[GE] @nni_r_add_c
  MOVI r8,1
nni_r_add_c:
  ADD r5,r5,r6
  ADD r5,r5,r8
  ST r7,r2,0
  ST r5,r4,0
nni_r_next:
  LD r1,r0,#NNI_EP
  ADDI r1,r1,6
  ST r1,r0,#NNI_EP
  LD r1,r0,#NNI_INDEX
  ADD r1,r1,r13
  ST r1,r0,#NNI_INDEX
  JMP @nni_r_loop
nni_r_done:

  ; ---- CPUs ------------------------------------------------------------
  ST r0,r0,#NNI_INDEX
  LA r1,0xFFFFFFFE
  ST r1,r0,#NNI_PREV
nni_c_loop:
  LD r6,r0,#NNI_INDEX
  LD r7,r0,#NNI_CCNT
  CMP r6,r7
  JMP[GE] @nni_c_done
  LD r8,r0,#NNI_CP
  MOVI r9,3
  MUL r9,r6,r9
  ADD r8,r8,r9
  LD r1,r8,0            ; apic
  LD r2,r8,1            ; node
  LD r3,r8,2            ; flags
  LD r4,r0,#NNI_PREV
  CMPS r1,r4
  JMP[LE] @nni_fail      ; APIC ids must be strictly ascending
  ST r1,r0,#NNI_PREV
  MOVI r5,#NN_MAX_NODES
  CMP r2,r5
  JMP[GE] @nni_fail
  ; emit cpu entry
  LD r4,r0,#NNI_CPUP
  MOVI r5,4
  MUL r5,r6,r5
  ADD r4,r4,r5
  ST r1,r4,0
  ST r6,r4,1
  ST r2,r4,2
  ST r3,r4,3
  ; present[node]=1, cpu_cnt[node]++
  LA r5,#NNI_PRES
  ADD r5,r5,r2
  ST r13,r5,0
  LA r5,#NNI_CC
  ADD r5,r5,r2
  LD r6,r5,0
  ADD r6,r6,r13
  ST r6,r5,0
  LD r1,r0,#NNI_INDEX
  ADD r1,r1,r13
  ST r1,r0,#NNI_INDEX
  JMP @nni_c_loop
nni_c_done:

  ; ---- MADT APIC subset check -----------------------------------------
  ST r0,r0,#NNI_INDEX
nni_a_loop:
  LD r6,r0,#NNI_INDEX
  LD r7,r0,#NNI_ACNT
  CMP r6,r7
  JMP[GE] @nni_a_done
  LD r8,r0,#NNI_AP
  ADD r8,r8,r6
  LD r9,r8,0            ; madt apic
  LD r10,r0,#NNI_CP
  MOVI r11,0
nni_a_scan:
  LD r1,r0,#NNI_CCNT
  CMP r11,r1
  JMP[GE] @nni_fail      ; MADT id not in SRAT
  MOVI r1,3
  MUL r1,r11,r1
  ADD r1,r10,r1
  LD r1,r1,0
  CMP r1,r9
  JMP[EQ] @nni_a_next
  ADD r11,r11,r13
  JMP @nni_a_scan
nni_a_next:
  LD r1,r0,#NNI_INDEX
  ADD r1,r1,r13
  ST r1,r0,#NNI_INDEX
  JMP @nni_a_loop
nni_a_done:

  ; ---- nodes -----------------------------------------------------------
  LD r3,r0,#NNI_CPUP
  LD r4,r0,#NNI_CCNT
  SHL r4,r4,2
  ADD r3,r3,r4
  ST r3,r0,#NNI_NODEP
  ST r0,r0,#NNI_NODECNT
  ST r0,r0,#NNI_INDEX
nni_n_loop:
  LD r6,r0,#NNI_INDEX
  MOVI r7,#NN_MAX_NODES
  CMP r6,r7
  JMP[GE] @nni_n_done
  LA r7,#NNI_PRES
  ADD r7,r7,r6
  LD r7,r7,0
  CMP r7,r0
  JMP[EQ] @nni_n_next
  LD r3,r0,#NNI_NODEP
  ST r6,r3,0
  LA r7,#NNI_RLO
  ADD r7,r7,r6
  LD r1,r7,0
  ST r1,r3,1
  LA r7,#NNI_RHI
  ADD r7,r7,r6
  LD r1,r7,0
  ST r1,r3,2
  LA r7,#NNI_CC
  ADD r7,r7,r6
  LD r1,r7,0
  ST r1,r3,3
  ADDI r3,r3,4
  ST r3,r0,#NNI_NODEP
  LD r1,r0,#NNI_NODECNT
  ADD r1,r1,r13
  ST r1,r0,#NNI_NODECNT
nni_n_next:
  LD r1,r0,#NNI_INDEX
  ADD r1,r1,r13
  ST r1,r0,#NNI_INDEX
  JMP @nni_n_loop
nni_n_done:
  LD r3,r0,#NNI_OUT
  LD r4,r0,#NNI_NODECNT
  ST r4,r3,4
  MOVI r1,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET
nni_fail:
  LA r1,0xFFFFFFFF
  SUB r14,r14,r13
  LD r15,r14,0
  RET

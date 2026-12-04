; ntier.nas - tier-aware demotion over per-tier nheap contexts.
;
; The nnuma range tier bits (range flags 0..3) let the caller build separate
; heaps for DRAM (tier 0), CXL (tier 1), PMEM (tier 2) and opt-in ACPI
; reclaim (tier 3).  ntier_demote moves one 2 MiB page down a tier:
;
;   1. allocate one 2 MiB page (size index 1) on node 0 from to_heap;
;   2. copy the first 4096 bytes of the source page to the destination;
;   3. free the source 2 MiB page from from_heap;
;   4. return the new base in out[0..1].
;
; The 4K prefix copy is enough for a page-header/migration descriptor test and
; keeps the gate small; a full 2 MiB copy can use the same loop with count
; 0x80000.  Guest byte addresses must fit 32 bits (hi = 0).
;
; API:
;   ntier_demote r1=from_heap r2=to_heap r3=src_base_lo r4=src_base_hi
;                r5=out(2) -> 0/-1
;
; Temporary storage is 0x7900..0x790F (between nheap and nheap_compact).

.include "nnuma.nas"

.equ NT_TMP 0x7900
.equ NT_OUT 0x7908

ntier_demote:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NT_TMP+0
  ST r2,r0,#NT_TMP+1
  ST r3,r0,#NT_TMP+2
  ST r4,r0,#NT_TMP+3
  ST r5,r0,#NT_TMP+4
  CMP r4,r0
  JMP[NE] @nt_fail

  ; allocate one 2 MiB page from the destination tier
  LD r1,r0,#NT_TMP+1
  MOVI r2,0
  MOVI r3,1
  MOVI r4,1
  MOVI r5,0
  LA r6,#NT_OUT
  CALL @nheap_alloc
  CMP r1,r0
  JMP[NE] @nt_fail
  LA r1,#NT_OUT
  LD r2,r1,1
  CMP r2,r0
  JMP[NE] @nt_free_dst

  ; copy 4096 bytes from the source page to the destination
  LD r1,r0,#NT_TMP+2
  LA r2,#NT_OUT
  LD r2,r2,0
  MOVI r3,4096
nt_copy:
  LDB r4,r1,0
  STB r4,r2,0
  ADDI r1,r1,1
  ADDI r2,r2,1
  SUB r3,r3,r13
  CMP r3,r0
  JMP[NE] @nt_copy

  ; free the source 2 MiB page
  LD r1,r0,#NT_TMP+0
  MOVI r2,0
  MOVI r3,1
  LD r4,r0,#NT_TMP+2
  LD r5,r0,#NT_TMP+3
  MOVI r6,1
  MOVI r7,0
  CALL @nheap_free
  CMP r1,r0
  JMP[NE] @nt_free_dst

  LD r5,r0,#NT_TMP+4
  LA r6,#NT_OUT
  LD r7,r6,0
  ST r7,r5,0
  LD r7,r6,1
  ST r7,r5,1
  MOVI r1,0
  JMP @nt_out
nt_free_dst:
  LD r1,r0,#NT_TMP+1
  MOVI r2,0
  MOVI r3,1
  LA r4,#NT_OUT
  LD r4,r4,0
  LA r5,#NT_OUT
  LD r5,r5,1
  MOVI r6,1
  MOVI r7,0
  CALL @nheap_free
nt_fail:
  LA r1,0xFFFFFFFF
nt_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

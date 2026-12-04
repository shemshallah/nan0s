; nheap_compact.nas - free-extent coalescing and 4K->2M->1G promotion.
;
; nheap keeps free extents in LIFO lists and never merges them.  This layer
; drains one node's three lists into a small sorted table, merges adjacent
; extents (same node only), then re-partitions each run into aligned 1G/2M/4K
; chunks and relinks the node's lists.  Descriptors are reused from the
; drained lists; extra descriptors are allocated only when promotion creates
; more chunks than the node had extents.
;
; Limits:
;   - at most NHC_MAX (128) free extents per node are compacted;
;   - extent page counts are 32-bit (the same limit nheap_alloc already has
;     for splitting), so one extent covers at most 2^32 4K pages;
;   - each merged run promotes at most one 1G and one 2M chunk per call.
;     Repeating the call promotes more; this bounds the temporary table.
;   - free/used/high-water counters are unchanged by compaction, because the
;     total free bytes per node do not change.
;
; API:
;   nheap_compact r1=ctx r2=node -> 0/-1.
;
; Temporary storage is 0x7A00..0x7FFF (below nnuma's 0x8000 scratch).

.include "nheap.nas"

.equ NHC_MAX    128
.equ NHC_AVAIL  0x7A00      ; 128 descriptor indices
.equ NHC_IN     0x7A80      ; 128 * {base_lo,base_hi,pages}
.equ NHC_OUT    0x7C00      ; 128 * {class,count,base_lo,base_hi}
.equ NHC_HEAD   0x7E00      ; 3 class heads
.equ NHC_TAIL   0x7E03      ; 3 class tails
.equ NHC_CTX    0x7E06
.equ NHC_NODE   0x7E07
.equ NHC_INN    0x7E08
.equ NHC_OUTN   0x7E09
.equ NHC_SIZE   0x7E0A
.equ NHC_B0     0x7E0B
.equ NHC_B1     0x7E0C
.equ NHC_P0     0x7E0D
.equ NHC_A0     0x7E0E
.equ NHC_A1     0x7E0F
.equ NHC_PF0    0x7E10
.equ NHC_T0     0x7E11
.equ NHC_T1     0x7E12
.equ NHC_T2     0x7E13
.equ NHC_T3     0x7E14

; r1=index -> r1=address of input entry {base_lo,base_hi,pages}. Clobbers r2.
nhc_in_addr:
  MOVI r2,3
  MUL r1,r1,r2
  LA r2,#NHC_IN
  ADD r1,r2,r1
  RET

; r1=class r2=count r3=base_lo r4=base_hi -> 0/-1.
nhc_emit:
  LD r5,r0,#NHC_OUTN
  MOVI r6,#NHC_MAX
  CMP r5,r6
  JMP[GE] @nhc_emit_fail
  SHL r6,r5,2
  LA r7,#NHC_OUT
  ADD r7,r7,r6
  ST r1,r7,0
  ST r2,r7,1
  ST r3,r7,2
  ST r4,r7,3
  ADDI r5,r5,1
  ST r5,r0,#NHC_OUTN
  MOVI r1,0
  RET
nhc_emit_fail:
  LA r1,0xFFFFFFFF
  RET

nheap_compact:
  ST r15,r14,0
  ADD r14,r14,r13
  CMP r1,r0
  JMP[EQ] @nc_fail
  ST r1,r0,#NHC_CTX
  ST r2,r0,#NHC_NODE
  LD r3,r1,5
  CMP r2,r3
  JMP[GE] @nc_fail

  ; ---- drain the node's three lists -------------------------------------
  MOVI r8,0                 ; in_n
  MOVI r9,0
  ST r9,r0,#NHC_SIZE
nc_drain_size:
  LD r9,r0,#NHC_SIZE
  MOVI r10,3
  CMP r9,r10
  JMP[GE] @nc_drain_done
  LD r1,r0,#NHC_CTX
  LD r2,r0,#NHC_NODE
  ADD r3,r9,r0
  CALL @nh_list_addr
  LD r4,r1,0                ; descriptor index
nc_drain_list:
  LA r5,0xFFFFFFFF
  CMP r4,r5
  JMP[EQ] @nc_drain_next
  MOVI r5,#NHC_MAX
  CMP r8,r5
  JMP[GE] @nc_fail
  ADD r10,r4,r0
  LD r1,r0,#NHC_CTX
  ADD r2,r10,r0
  CALL @nh_desc_addr
  ADD r11,r1,r0             ; descriptor address
  LA r5,#NHC_AVAIL
  ADD r5,r5,r8
  ST r10,r5,0
  MOVI r5,3
  MUL r5,r8,r5
  LA r6,#NHC_IN
  ADD r5,r6,r5              ; input entry address
  LD r6,r11,1
  ST r6,r5,0
  LD r6,r11,2
  ST r6,r5,1
  LD r6,r11,3               ; count_lo
  LD r7,r0,#NHC_SIZE
  CMP r7,r0
  JMP[EQ] @nc_pages_ok
  MOVI r9,1
  CMP r7,r9
  JMP[EQ] @nc_pages_2m
  SHL r6,r6,18
  JMP @nc_pages_ok
nc_pages_2m:
  SHL r6,r6,9
nc_pages_ok:
  ST r6,r5,2
  LD r4,r11,0
  ADDI r8,r8,1
  JMP @nc_drain_list
nc_drain_next:
  LD r9,r0,#NHC_SIZE
  ADDI r9,r9,1
  ST r9,r0,#NHC_SIZE
  JMP @nc_drain_size
nc_drain_done:
  ST r8,r0,#NHC_INN

  ; ---- insertion sort by 64-bit base ------------------------------------
  MOVI r8,1
nc_sort_i:
  LD r5,r0,#NHC_INN
  CMP r8,r5
  JMP[GE] @nc_sort_done
  ADD r9,r8,r0
nc_sort_j:
  CMP r9,r0
  JMP[EQ] @nc_sort_next
  ADD r1,r9,r0
  CALL @nhc_in_addr
  ADD r10,r1,r0
  ADDI r9,r9,-1
  ADD r1,r9,r0
  CALL @nhc_in_addr
  ADD r11,r1,r0
  LD r1,r11,0
  LD r2,r11,1
  LD r3,r10,0
  LD r4,r10,1
  CALL @n64_cmp
  MOVI r5,1
  CMP r1,r5
  JMP[NE] @nc_sort_next
  LD r5,r11,0
  LD r6,r10,0
  ST r6,r11,0
  ST r5,r10,0
  LD r5,r11,1
  LD r6,r10,1
  ST r6,r11,1
  ST r5,r10,1
  LD r5,r11,2
  LD r6,r10,2
  ST r6,r11,2
  ST r5,r10,2
  JMP @nc_sort_j
nc_sort_next:
  ADDI r8,r8,1
  JMP @nc_sort_i
nc_sort_done:

  ; ---- merge adjacent runs ----------------------------------------------
  MOVI r8,0
nc_merge:
  LD r5,r0,#NHC_INN
  ADDI r6,r8,1
  CMP r6,r5
  JMP[GE] @nc_merge_done
  ADD r1,r8,r0
  CALL @nhc_in_addr
  ADD r10,r1,r0
  ADDI r1,r8,1
  CALL @nhc_in_addr
  ADD r11,r1,r0
  LD r5,r11,0
  ST r5,r0,#NHC_T0
  LD r5,r11,1
  ST r5,r0,#NHC_T1
  ; end = base_i + pages_i*4096
  LD r2,r10,2
  MOVI r3,0
  MOVI r1,4096
  CALL @n64_mul32
  ADD r3,r1,r0
  ADD r4,r2,r0
  LD r1,r10,0
  LD r2,r10,1
  CALL @n64_add
  LD r3,r0,#NHC_T0
  LD r4,r0,#NHC_T1
  CALL @n64_cmp
  CMP r1,r0
  JMP[NE] @nc_merge_next
  ; pages_i += pages_{i+1}
  LD r1,r10,2
  LD r2,r11,2
  ADD r1,r1,r2
  ST r1,r10,2
  ; remove entry i+1
  ADDI r9,r8,1
nc_shift:
  LD r5,r0,#NHC_INN
  ADDI r6,r9,1
  CMP r6,r5
  JMP[GE] @nc_shift_done
  ADDI r1,r9,1
  CALL @nhc_in_addr
  ADD r11,r1,r0
  ADD r1,r9,r0
  CALL @nhc_in_addr
  ADD r10,r1,r0
  LD r5,r11,0
  ST r5,r10,0
  LD r5,r11,1
  ST r5,r10,1
  LD r5,r11,2
  ST r5,r10,2
  ADDI r9,r9,1
  JMP @nc_shift
nc_shift_done:
  LD r5,r0,#NHC_INN
  ADDI r5,r5,-1
  ST r5,r0,#NHC_INN
  JMP @nc_merge
nc_merge_next:
  ADDI r8,r8,1
  JMP @nc_merge
nc_merge_done:

  ; ---- carve aligned chunks ---------------------------------------------
  ST r0,r0,#NHC_OUTN
  MOVI r8,0
nc_carve:
  LD r5,r0,#NHC_INN
  CMP r8,r5
  JMP[GE] @nc_carve_done
  ADD r1,r8,r0
  CALL @nhc_in_addr
  ADD r10,r1,r0
  LD r9,r10,0
  ST r9,r0,#NHC_B0
  LD r9,r10,1
  ST r9,r0,#NHC_B1
  LD r9,r10,2
  ST r9,r0,#NHC_P0

  ; one 1G chunk when aligned and large enough
  LD r9,r0,#NHC_P0
  LA r5,0x40000
  CMP r9,r5
  JMP[LT] @nc_try_2m
  LD r9,r0,#NHC_B0
  LA r5,0x3FFFFFFF
  BOOL.8 r9,r9,r5
  CMP r9,r0
  JMP[NE] @nc_try_2m
  MOVI r1,2
  MOVI r2,1
  LD r3,r0,#NHC_B0
  LD r4,r0,#NHC_B1
  CALL @nhc_emit
  CMP r1,r0
  JMP[NE] @nc_fail
  LD r1,r0,#NHC_B0
  LD r2,r0,#NHC_B1
  LA r3,0x40000000
  MOVI r4,0
  CALL @n64_add
  ST r1,r0,#NHC_B0
  ST r2,r0,#NHC_B1
  LD r1,r0,#NHC_P0
  LA r2,0x40000
  SUB r1,r1,r2
  ST r1,r0,#NHC_P0

nc_try_2m:
  LD r9,r0,#NHC_P0
  MOVI r5,512
  CMP r9,r5
  JMP[LT] @nc_carve_4k
  LD r1,r0,#NHC_B0
  LD r2,r0,#NHC_B1
  LA r3,0x200000
  CALL @n64_alignup
  ST r1,r0,#NHC_A0
  ST r2,r0,#NHC_A1
  LD r3,r0,#NHC_B0
  LD r4,r0,#NHC_B1
  CALL @n64_sub
  SHR r3,r1,12
  SHL r4,r2,20
  BOOL.14 r3,r3,r4
  ST r3,r0,#NHC_PF0
  LD r5,r0,#NHC_P0
  CMP r3,r5
  JMP[GE] @nc_carve_4k
  CMP r3,r0
  JMP[EQ] @nc_no_prefix
  MOVI r1,0
  ADD r2,r3,r0
  LD r3,r0,#NHC_B0
  LD r4,r0,#NHC_B1
  CALL @nhc_emit
  CMP r1,r0
  JMP[NE] @nc_fail
nc_no_prefix:
  LD r1,r0,#NHC_A0
  LD r2,r0,#NHC_A1
  ST r1,r0,#NHC_B0
  ST r2,r0,#NHC_B1
  LD r1,r0,#NHC_P0
  LD r2,r0,#NHC_PF0
  SUB r1,r1,r2
  ST r1,r0,#NHC_P0
  LD r9,r0,#NHC_P0
  MOVI r5,512
  CMP r9,r5
  JMP[LT] @nc_carve_4k
  MOVI r1,1
  MOVI r2,1
  LD r3,r0,#NHC_B0
  LD r4,r0,#NHC_B1
  CALL @nhc_emit
  CMP r1,r0
  JMP[NE] @nc_fail
  LD r1,r0,#NHC_B0
  LD r2,r0,#NHC_B1
  LA r3,0x200000
  MOVI r4,0
  CALL @n64_add
  ST r1,r0,#NHC_B0
  ST r2,r0,#NHC_B1
  LD r1,r0,#NHC_P0
  MOVI r2,512
  SUB r1,r1,r2
  ST r1,r0,#NHC_P0

nc_carve_4k:
  LD r9,r0,#NHC_P0
  CMP r9,r0
  JMP[EQ] @nc_carve_next
  MOVI r1,0
  ADD r2,r9,r0
  LD r3,r0,#NHC_B0
  LD r4,r0,#NHC_B1
  CALL @nhc_emit
  CMP r1,r0
  JMP[NE] @nc_fail
nc_carve_next:
  ADDI r8,r8,1
  JMP @nc_carve
nc_carve_done:

  ; ---- capacity check ----------------------------------------------------
  LD r8,r0,#NHC_OUTN
  LD r9,r0,#NHC_INN
  MOVI r10,0
  CMP r8,r9
  JMP[LE] @nc_cap_ok
  SUB r10,r8,r9
nc_cap_ok:
  LD r1,r0,#NHC_CTX
  LD r5,r1,2
  LD r6,r1,1
  ADD r7,r5,r10
  CMP r7,r6
  JMP[GT] @nc_fail

  ; ---- reset this node's lists ------------------------------------------
  MOVI r11,0
nc_reset:
  MOVI r12,3
  CMP r11,r12
  JMP[GE] @nc_reset_done
  LD r1,r0,#NHC_CTX
  LD r2,r0,#NHC_NODE
  ADD r3,r11,r0
  CALL @nh_list_addr
  LA r2,0xFFFFFFFF
  ST r2,r1,0
  ADDI r11,r11,1
  JMP @nc_reset
nc_reset_done:
  LA r1,#NHC_HEAD
  LA r2,0xFFFFFFFF
  ST r2,r1,0
  ST r2,r1,1
  ST r2,r1,2
  LA r1,#NHC_TAIL
  ST r2,r1,0
  ST r2,r1,1
  ST r2,r1,2

  ; ---- relink output chunks ---------------------------------------------
  MOVI r8,0
nc_link:
  LD r9,r0,#NHC_OUTN
  CMP r8,r9
  JMP[GE] @nc_link_done
  LD r10,r0,#NHC_INN
  CMP r8,r10
  JMP[GE] @nc_link_new
  LA r1,#NHC_AVAIL
  ADD r1,r1,r8
  LD r10,r1,0
  JMP @nc_link_have
nc_link_new:
  LD r1,r0,#NHC_CTX
  LD r10,r1,2
  ADDI r2,r10,1
  ST r2,r1,2
nc_link_have:
  SHL r1,r8,2
  LA r2,#NHC_OUT
  ADD r1,r2,r1
  LD r2,r1,0                ; class
  LD r3,r1,1                ; count
  LD r4,r1,2                ; base_lo
  LD r5,r1,3                ; base_hi
  LD r6,r0,#NHC_CTX
  LD r6,r6,0
  SHL r7,r10,3
  ADD r7,r6,r7
  LA r6,0xFFFFFFFF
  ST r6,r7,0
  ST r4,r7,1
  ST r5,r7,2
  ST r3,r7,3
  ST r0,r7,4
  LA r6,#NHC_TAIL
  ADD r6,r6,r2
  LD r9,r6,0
  LA r5,0xFFFFFFFF
  CMP r9,r5
  JMP[NE] @nc_link_nonempty
  LA r6,#NHC_HEAD
  ADD r6,r6,r2
  ST r10,r6,0
  JMP @nc_link_tail
nc_link_nonempty:
  LD r6,r0,#NHC_CTX
  LD r6,r6,0
  SHL r5,r9,3
  ADD r6,r6,r5
  ST r10,r6,0
nc_link_tail:
  LA r6,#NHC_TAIL
  ADD r6,r6,r2
  ST r10,r6,0
  ADDI r8,r8,1
  JMP @nc_link
nc_link_done:
  MOVI r11,0
nc_head:
  MOVI r12,3
  CMP r11,r12
  JMP[GE] @nc_ok
  LA r1,#NHC_HEAD
  ADD r1,r1,r11
  LD r2,r1,0
  ST r2,r0,#NHC_T0
  LD r1,r0,#NHC_CTX
  LD r2,r0,#NHC_NODE
  ADD r3,r11,r0
  CALL @nh_list_addr
  LD r2,r0,#NHC_T0
  ST r2,r1,0
  ADDI r11,r11,1
  JMP @nc_head
nc_ok:
  MOVI r1,0
  JMP @nc_out
nc_fail:
  LA r1,0xFFFFFFFF
nc_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; nheap.nas - 64-bit per-NUMA page allocator with 4K/2M/1G free lists.
;
; All pointers/counts are (lo,hi) pairs.  The caller supplies the descriptor
; pool and the per-(node,size) list heads, so the allocator has no hidden
; fixed-size heap.  Lists are LIFO free extents; allocation searches for a
; fitting extent and splits it.  Free is push-only (no coalescing yet).
;
; Context (8 words):
;   +0 desc_base   +1 desc_capacity  +2 desc_used
;   +3 list_base   +4 list_entries   +5 node_count
;   +6 size_count  +7 counters block (0 = disabled)
;
; Optional counters block (nheap_counters): 6 words per node:
;   +0 free_lo +1 free_hi   +2 used_lo +3 used_hi
;   +4 high_lo +5 high_hi   (high-water = peak used bytes)
; nheap_add/alloc/free update them only when ctx+7 is non-zero.
;
; Descriptor (8 words):
;   +0 next  +1 base_lo +2 base_hi +3 count_lo +4 count_hi
;   +5..7 reserved
;
; size index: 0 = 4 KiB, 1 = 2 MiB, 2 = 1 GiB.
;
; API:
;   nheap_init  r1=ctx r2=desc_base r3=desc_capacity r4=list_base
;               r5=list_entries r6=node_count -> 0
;   nheap_add   r1=ctx r2=node r3=size r4=base_lo r5=base_hi
;               r6=count_lo r7=count_hi -> 0/-1
;   nheap_alloc r1=ctx r2=node r3=size r4=count_lo r5=count_hi
;               r6=out -> 0/-1; out[0]=base_lo out[1]=base_hi
;   nheap_free  r1=ctx r2=node r3=size r4=base_lo r5=base_hi
;               r6=count_lo r7=count_hi -> 0/-1
;   nheap_stats r1=ctx r2=node r3=size r4=out -> 0/-1
;               out[0..1]=free pages, out[2]=extents,
;               out[4..5]=free bytes
;   nheap_counters r1=ctx r2=block r3=nodes -> 0/-1
;               block is 6*nodes words; zeroes it and enables updates.
;   nheap_counter_get r1=ctx r2=node r3=out(6) -> 0/-1
;               out[0..1]=free bytes, out[2..3]=used bytes,
;               out[4..5]=high-water used bytes.

.include "n64.nas"

; Scratch is above the low code window: larger linked images (nnuma_test is
; ~1.1K words of code) must not be overwritten by allocator bookkeeping.
.equ NH_TMP 0x7800

; r1=size index -> r1=page bytes lo r2=hi
nh_pagesize:
  CMP r1,r0
  JMP[EQ] @nh_ps4k
  MOVI r3,1
  CMP r1,r3
  JMP[EQ] @nh_ps2m
  LA r1,0x40000000
  MOVI r2,0
  RET
nh_ps2m:
  LA r1,0x200000
  MOVI r2,0
  RET
nh_ps4k:
  MOVI r1,0x1000
  MOVI r2,0
  RET

; r1=ctx r2=node r3=size -> r1=list head address
nh_list_addr:
  MOVI r4,3
  MUL r5,r2,r4
  ADD r5,r5,r3
  LD r6,r1,3
  ADD r1,r6,r5
  RET

; r1=ctx r2=index -> r1=descriptor address
nh_desc_addr:
  SHL r3,r2,3
  LD r4,r1,0
  ADD r1,r4,r3
  RET

nheap_init:
  ST r2,r1,0
  ST r3,r1,1
  ST r0,r1,2
  ST r4,r1,3
  ST r5,r1,4
  ST r6,r1,5
  MOVI r2,3
  ST r2,r1,6
  ST r0,r1,7
  MOVI r7,0
  LA r8,0xFFFFFFFF
nh_init_l:
  CMP r7,r5
  JMP[GE] @nh_init_done
  ADD r9,r4,r7
  ST r8,r9,0
  ADDI r7,r7,1
  JMP @nh_init_l
nh_init_done:
  MOVI r1,0
  RET

; r1=ctx r2=node r3=bytes_lo r4=bytes_hi r5=mode -> 0.
; mode 0 add free, 1 allocate (free-=, used+=, high=max),
; mode 3 free (used-=, free+=, high=max).  No-op when counters are disabled.
nh_cnt_update:
  ST r15,r14,0
  ADD r14,r14,r13
  CMP r1,r0
  JMP[EQ] @nhcu_ok
  LD r6,r1,7
  CMP r6,r0
  JMP[EQ] @nhcu_ok
  MOVI r7,6
  MUL r7,r2,r7
  ADD r6,r6,r7
  CMP r5,r0
  JMP[EQ] @nhcu_add
  MOVI r7,1
  CMP r5,r7
  JMP[EQ] @nhcu_alloc
  ; mode 3: used -= bytes, then free += bytes
  LD r1,r6,2
  LD r2,r6,3
  CALL @n64_sub
  ST r1,r6,2
  ST r2,r6,3
  JMP @nhcu_add
nhcu_alloc:
  ; free -= bytes
  LD r1,r6,0
  LD r2,r6,1
  CALL @n64_sub
  ST r1,r6,0
  ST r2,r6,1
  ; used += bytes
  LD r1,r6,2
  LD r2,r6,3
  CALL @n64_add
  ST r1,r6,2
  ST r2,r6,3
  JMP @nhcu_high
nhcu_add:
  LD r1,r6,0
  LD r2,r6,1
  CALL @n64_add
  ST r1,r6,0
  ST r2,r6,1
nhcu_high:
  ; high-water = max(high, used)
  LD r1,r6,4
  LD r2,r6,5
  LD r3,r6,2
  LD r4,r6,3
  CALL @n64_cmp
  LA r7,0xFFFFFFFF
  CMP r1,r7
  JMP[NE] @nhcu_ok
  LD r1,r6,2
  LD r2,r6,3
  ST r1,r6,4
  ST r2,r6,5
nhcu_ok:
  MOVI r1,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; r1=ctx r2=counters block r3=node count -> 0/-1.
nheap_counters:
  CMP r1,r0
  JMP[EQ] @nhc_fail
  CMP r3,r0
  JMP[EQ] @nhc_fail
  LD r4,r1,5
  CMP r3,r4
  JMP[GT] @nhc_fail
  ST r2,r1,7
  CMP r2,r0
  JMP[EQ] @nhc_ok
  MOVI r5,6
  MUL r6,r3,r5
  ADD r6,r2,r6
nhc_zero:
  CMP r2,r6
  JMP[GE] @nhc_ok
  ST r0,r2,0
  ADDI r2,r2,1
  JMP @nhc_zero
nhc_ok:
  MOVI r1,0
  RET
nhc_fail:
  LA r1,0xFFFFFFFF
  RET

; r1=ctx r2=node r3=out(6) -> 0/-1.
nheap_counter_get:
  CMP r1,r0
  JMP[EQ] @nhcg_fail
  LD r4,r1,7
  CMP r4,r0
  JMP[EQ] @nhcg_fail
  LD r5,r1,5
  CMP r2,r5
  JMP[GE] @nhcg_fail
  MOVI r6,6
  MUL r6,r2,r6
  ADD r4,r4,r6
  LD r5,r4,0
  ST r5,r3,0
  LD r5,r4,1
  ST r5,r3,1
  LD r5,r4,2
  ST r5,r3,2
  LD r5,r4,3
  ST r5,r3,3
  LD r5,r4,4
  ST r5,r3,4
  LD r5,r4,5
  ST r5,r3,5
  MOVI r1,0
  RET
nhcg_fail:
  LA r1,0xFFFFFFFF
  RET

nheap_add:
  MOVI r8,0
  JMP @nh_add_entry
nheap_free:
  MOVI r8,1
nh_add_entry:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NH_TMP+0
  ST r2,r0,#NH_TMP+1
  ST r3,r0,#NH_TMP+2
  ST r4,r0,#NH_TMP+3
  ST r5,r0,#NH_TMP+4
  ST r6,r0,#NH_TMP+5
  ST r7,r0,#NH_TMP+6
  ST r8,r0,#NH_TMP+13

  LD r1,r0,#NH_TMP+0
  LD r2,r0,#NH_TMP+1
  LD r3,r1,5
  CMP r2,r3
  JMP[GE] @nh_add_fail
  LD r3,r0,#NH_TMP+2
  MOVI r4,3
  CMP r3,r4
  JMP[GE] @nh_add_fail
  LD r6,r0,#NH_TMP+5
  LD r7,r0,#NH_TMP+6
  CMP r6,r0
  JMP[NE] @nh_add_cnt_ok
  CMP r7,r0
  JMP[EQ] @nh_add_fail
nh_add_cnt_ok:
  LD r1,r0,#NH_TMP+0
  LD r2,r1,2
  LD r3,r1,1
  CMP r2,r3
  JMP[GE] @nh_add_fail
  ST r2,r0,#NH_TMP+7
  ADDI r3,r2,1
  ST r3,r1,2

  CALL @nh_desc_addr
  ST r1,r0,#NH_TMP+8
  LD r1,r0,#NH_TMP+0
  LD r2,r0,#NH_TMP+1
  LD r3,r0,#NH_TMP+2
  CALL @nh_list_addr
  ST r1,r0,#NH_TMP+9
  LD r2,r1,0
  ST r2,r0,#NH_TMP+10

  LD r1,r0,#NH_TMP+8
  LD r2,r0,#NH_TMP+10
  ST r2,r1,0
  LD r2,r0,#NH_TMP+3
  ST r2,r1,1
  LD r2,r0,#NH_TMP+4
  ST r2,r1,2
  LD r2,r0,#NH_TMP+5
  ST r2,r1,3
  LD r2,r0,#NH_TMP+6
  ST r2,r1,4
  ST r0,r1,5
  ST r0,r1,6
  ST r0,r1,7

  LD r1,r0,#NH_TMP+9
  LD r2,r0,#NH_TMP+7
  ST r2,r1,0
  ; counters: bytes = count * page_size; add or free mode
  LD r1,r0,#NH_TMP+2
  CALL @nh_pagesize
  ST r1,r0,#NH_TMP+11
  ST r2,r0,#NH_TMP+12
  LD r1,r0,#NH_TMP+5
  LD r2,r0,#NH_TMP+11
  LD r3,r0,#NH_TMP+12
  CALL @n64_mul32
  ADD r3,r1,r0
  ADD r4,r2,r0
  LD r1,r0,#NH_TMP+0
  LD r2,r0,#NH_TMP+1
  MOVI r5,0
  LD r6,r0,#NH_TMP+13
  CMP r6,r0
  JMP[EQ] @nh_add_cnt
  MOVI r5,3
nh_add_cnt:
  CALL @nh_cnt_update
  MOVI r1,0
  JMP @nh_add_done
nh_add_fail:
  LA r1,0xFFFFFFFF
nh_add_done:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

nheap_alloc:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NH_TMP+0
  ST r2,r0,#NH_TMP+1
  ST r3,r0,#NH_TMP+2
  ST r4,r0,#NH_TMP+3
  ST r5,r0,#NH_TMP+4
  ST r6,r0,#NH_TMP+5

  LD r1,r0,#NH_TMP+0
  LD r2,r0,#NH_TMP+1
  LD r3,r1,5
  CMP r2,r3
  JMP[GE] @nh_alloc_fail
  LD r3,r0,#NH_TMP+2
  MOVI r4,3
  CMP r3,r4
  JMP[GE] @nh_alloc_fail

  LD r1,r0,#NH_TMP+0
  LD r2,r0,#NH_TMP+1
  LD r3,r0,#NH_TMP+2
  CALL @nh_list_addr
  ST r1,r0,#NH_TMP+9
  LA r1,0xFFFFFFFF
  ST r1,r0,#NH_TMP+6
  LD r1,r0,#NH_TMP+9
  LD r2,r1,0
  ST r2,r0,#NH_TMP+7

nh_alloc_loop:
  LD r1,r0,#NH_TMP+7
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[EQ] @nh_alloc_fail

  LD r1,r0,#NH_TMP+0
  LD r2,r0,#NH_TMP+7
  CALL @nh_desc_addr
  ST r1,r0,#NH_TMP+8

  LD r3,r0,#NH_TMP+8
  LD r1,r3,3
  LD r2,r3,4
  LD r3,r0,#NH_TMP+3
  LD r4,r0,#NH_TMP+4
  CALL @n64_cmp
  LA r8,0xFFFFFFFF
  CMP r1,r8
  JMP[EQ] @nh_alloc_next

  LD r5,r0,#NH_TMP+5
  LD r1,r0,#NH_TMP+8
  LD r2,r1,1
  ST r2,r5,0
  LD r2,r1,2
  ST r2,r5,1

  LD r3,r0,#NH_TMP+8
  LD r1,r3,3
  LD r2,r3,4
  LD r3,r0,#NH_TMP+3
  LD r4,r0,#NH_TMP+4
  CALL @n64_cmp
  CMP r1,r0
  JMP[NE] @nh_alloc_partial

  LD r1,r0,#NH_TMP+8
  LD r2,r1,0
  ST r2,r0,#NH_TMP+12
  LD r1,r0,#NH_TMP+6
  LA r3,0xFFFFFFFF
  CMP r1,r3
  JMP[EQ] @nh_alloc_rm_head
  LD r1,r0,#NH_TMP+0
  LD r2,r0,#NH_TMP+6
  CALL @nh_desc_addr
  LD r3,r0,#NH_TMP+12
  ST r3,r1,0
  JMP @nh_alloc_ok
nh_alloc_rm_head:
  LD r1,r0,#NH_TMP+9
  LD r2,r0,#NH_TMP+12
  ST r2,r1,0
  JMP @nh_alloc_ok

nh_alloc_partial:
  LD r1,r0,#NH_TMP+2
  CALL @nh_pagesize
  ST r1,r0,#NH_TMP+13
  LD r1,r0,#NH_TMP+3
  LD r2,r0,#NH_TMP+13
  MOVI r3,0
  CALL @n64_mul32
  ST r1,r0,#NH_TMP+10
  ST r2,r0,#NH_TMP+11

  LD r1,r0,#NH_TMP+8
  LD r1,r1,1
  LD r2,r0,#NH_TMP+8
  LD r2,r2,2
  LD r3,r0,#NH_TMP+10
  LD r4,r0,#NH_TMP+11
  CALL @n64_add
  LD r3,r0,#NH_TMP+8
  ST r1,r3,1
  ST r2,r3,2

  LD r1,r0,#NH_TMP+8
  LD r1,r1,3
  LD r2,r0,#NH_TMP+8
  LD r2,r2,4
  LD r3,r0,#NH_TMP+3
  LD r4,r0,#NH_TMP+4
  CALL @n64_sub
  LD r3,r0,#NH_TMP+8
  ST r1,r3,3
  ST r2,r3,4
  JMP @nh_alloc_ok

nh_alloc_next:
  LD r1,r0,#NH_TMP+7
  ST r1,r0,#NH_TMP+6
  LD r1,r0,#NH_TMP+8
  LD r2,r1,0
  ST r2,r0,#NH_TMP+7
  JMP @nh_alloc_loop

nh_alloc_fail:
  LA r1,0xFFFFFFFF
  JMP @nh_alloc_done
nh_alloc_ok:
  ; counters: free -= bytes, used += bytes, high-water = peak used
  LD r1,r0,#NH_TMP+2
  CALL @nh_pagesize
  ST r1,r0,#NH_TMP+11
  ST r2,r0,#NH_TMP+12
  LD r1,r0,#NH_TMP+3
  LD r2,r0,#NH_TMP+11
  LD r3,r0,#NH_TMP+12
  CALL @n64_mul32
  ADD r3,r1,r0
  ADD r4,r2,r0
  LD r1,r0,#NH_TMP+0
  LD r2,r0,#NH_TMP+1
  MOVI r5,1
  CALL @nh_cnt_update
  MOVI r1,0
nh_alloc_done:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

nheap_stats:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NH_TMP+0
  ST r2,r0,#NH_TMP+1
  ST r3,r0,#NH_TMP+2
  ST r4,r0,#NH_TMP+3

  LD r1,r0,#NH_TMP+0
  LD r2,r0,#NH_TMP+1
  LD r3,r0,#NH_TMP+2
  CALL @nh_list_addr
  LD r6,r1,0

  MOVI r10,0
  MOVI r11,0
  MOVI r12,0
nh_stat_loop:
  LA r1,0xFFFFFFFF
  CMP r6,r1
  JMP[EQ] @nh_stat_done
  LD r1,r0,#NH_TMP+0
  ADD r2,r6,r0
  CALL @nh_desc_addr
  ST r1,r0,#NH_TMP+4
  LD r3,r1,3
  LD r4,r1,4
  ADD r1,r10,r0
  ADD r2,r11,r0
  CALL @n64_add
  ADD r10,r1,r0
  ADD r11,r2,r0
  ADDI r12,r12,1
  LD r1,r0,#NH_TMP+4
  LD r6,r1,0
  JMP @nh_stat_loop

nh_stat_done:
  LD r5,r0,#NH_TMP+3
  ST r10,r5,0
  ST r11,r5,1
  ST r12,r5,2
  ST r0,r5,3
  CMP r11,r0
  JMP[NE] @nh_stat_fail
  LD r1,r0,#NH_TMP+2
  CALL @nh_pagesize
  ADD r3,r2,r0
  ADD r2,r1,r0
  ADD r1,r10,r0
  CALL @n64_mul32
  LD r5,r0,#NH_TMP+3
  ST r1,r5,4
  ST r2,r5,5
  MOVI r1,0
  JMP @nh_stat_out
nh_stat_fail:
  LA r1,0xFFFFFFFF
nh_stat_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

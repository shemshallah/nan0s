; nansched_kv.nas - tier-aware KV placement over per-tier nheap contexts.
;
; The caller supplies three heap contexts (HBM, CXL, PMEM) in r5; each is a
; normal nheap built by the caller.  nkv_place rounds the KV byte count up to
; 4 KiB pages, tries HBM -> CXL -> PMEM, records the slab base/bytes/node in
; the task and stores the chosen tier in the task's KV flags.
;
; Include nheap.nas and nansched_mp.nas before this file.
;
; API:
;   nkv_place r1=ctx r2=id r3=bytes r4=node r5=heaps(3) -> 0/-1
;     heaps[0..2] point at the HBM/CXL/PMEM nheap contexts.

.equ NKV_TIER_MAX 3

nkv_place:
  ST r15,r14,0
  ADDI r14,r14,#NSD_FRAME
  ST r6,r14,1
  ST r7,r14,2
  ST r8,r14,3
  ST r9,r14,4
  ST r10,r14,5
  ST r11,r14,6
  ST r12,r14,7
  ST r1,r14,8
  ST r2,r14,9
  ST r3,r14,10
  ST r4,r14,11
  ST r5,r14,12
  CMP r1,r0
  JMP[EQ] @nkv_fail
  LD r6,r1,#NSD_C_CAP
  CMP r2,r6
  JMP[GE] @nkv_fail
  CMP r3,r0
  JMP[EQ] @nkv_fail
  CMP r5,r0
  JMP[EQ] @nkv_fail
  ; pages = ceil(bytes / 4096)
  ADDI r3,r3,4095
  SHR r3,r3,12
  ST r3,r14,14
  MOVI r3,0
  ST r3,r14,13
nkv_tier:
  LD r3,r14,13
  MOVI r4,#NKV_TIER_MAX
  CMP r3,r4
  JMP[GE] @nkv_fail
  LD r5,r14,12
  ADD r5,r5,r3
  LD r1,r5,0
  CMP r1,r0
  JMP[EQ] @nkv_next
  LD r2,r14,11
  MOVI r3,0
  LD r4,r14,14
  MOVI r5,0
  ADDI r6,r14,15
  CALL @nheap_alloc
  CMP r1,r0
  JMP[EQ] @nkv_got
nkv_next:
  LD r3,r14,13
  ADD r3,r3,r13
  ST r3,r14,13
  JMP @nkv_tier
nkv_got:
  LD r1,r14,8
  LD r2,r14,9
  LD r3,r14,15
  LD r4,r14,10
  LD r5,r14,11
  CALL @nsched_kv
  CMP r1,r0
  JMP[NE] @nkv_fail
  LD r1,r14,8
  LD r2,r14,9
  LD r3,r14,13
  CALL @nsched_kv_tier
  CMP r1,r0
  JMP[NE] @nkv_fail
  MOVI r1,0
  JMP @nkv_out
nkv_fail:
  LA r1,0xFFFFFFFF
nkv_out:
  LD r6,r14,1
  LD r7,r14,2
  LD r8,r14,3
  LD r9,r14,4
  LD r10,r14,5
  LD r11,r14,6
  LD r12,r14,7
  ADDI r14,r14,#NSD_FRAME_NEG
  LD r15,r14,0
  RET

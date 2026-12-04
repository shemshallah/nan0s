; nheap_compact_test.nas - fragmentation, coalescing and 4K->2M->1G.
;
; Node 0 gets 8 adjacent 64-page 4K extents (2 MiB total); compaction must
; merge them into one 2 MiB extent and a 2 MiB allocation must succeed.
; Node 1 gets 8 adjacent 64-page 4K extents and 8 adjacent 64-page 2 MiB
; extents (1 GiB total); compacting node 1 must leave node 0 alone, promote
; the 4K run to 2 MiB and the 2 MiB run to 1 GiB.  Counters must not change
; across compaction.

.org 0
JMP @main

.include "../lib/nheap_compact.nas"

.equ CTX     0x2000
.equ CNT     0x2100
.equ CNTOUT  0x2200
.equ STAT    0x2300
.equ EXP     0x2308
.equ DESCS   0x3000
.equ LISTS   0x3800
.equ ABUF    0x3900

main:
  MOVI r13,1
  MOVI r14,0x6000

  LA r1,#CTX
  LA r2,#DESCS
  MOVI r3,64
  LA r4,#LISTS
  MOVI r5,6
  MOVI r6,2
  CALL @nheap_init
  LA r1,#CTX
  LA r2,#CNT
  MOVI r3,2
  CALL @nheap_counters
  CMP r1,r0
  JMP[NE] @die

  ; node 0: 8 x 64 4K pages at 0, 256 KiB apart
  MOVI r10,0
add0:
  MOVI r2,8
  CMP r10,r2
  JMP[GE] @add0_done
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,0
  SHL r4,r10,18
  MOVI r5,0
  MOVI r6,64
  MOVI r7,0
  CALL @nheap_add
  CMP r1,r0
  JMP[NE] @die
  ADDI r10,r10,1
  JMP @add0
add0_done:

  ; node 1: 8 x 64 4K pages at 16 MiB, 256 KiB apart
  MOVI r10,0
add1:
  MOVI r2,8
  CMP r10,r2
  JMP[GE] @add1_done
  LA r1,#CTX
  MOVI r2,1
  MOVI r3,0
  SHL r4,r10,18
  MOVI r5,0
  LA r6,0x1000000
  ADD r4,r4,r6
  MOVI r6,64
  MOVI r7,0
  CALL @nheap_add
  CMP r1,r0
  JMP[NE] @die
  ADDI r10,r10,1
  JMP @add1
add1_done:

  ; compact node 0: 512 4K pages -> one 2 MiB page
  LA r1,#CTX
  MOVI r2,0
  CALL @nheap_compact
  CMP r1,r0
  JMP[NE] @die
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,0
  MOVI r4,0
  MOVI r5,0
  CALL @t_stat
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,1
  MOVI r4,1
  MOVI r5,1
  CALL @t_stat
  ; node 1's 4K extents must be untouched
  LA r1,#CTX
  MOVI r2,1
  MOVI r3,0
  MOVI r4,512
  MOVI r5,8
  CALL @t_stat

  ; allocate the promoted 2 MiB page from node 0
  LA r1,#CTX
  MOVI r2,0
  MOVI r3,1
  MOVI r4,1
  MOVI r5,0
  LA r6,#ABUF
  CALL @nheap_alloc
  CMP r1,r0
  JMP[NE] @die

  ; node 1: 8 x 64 2 MiB pages at 1 GiB, 128 MiB apart
  MOVI r10,0
add1_2m:
  MOVI r2,8
  CMP r10,r2
  JMP[GE] @add1_2m_done
  LA r1,#CTX
  MOVI r2,1
  MOVI r3,1
  SHL r4,r10,27
  MOVI r5,0
  LA r6,0x40000000
  ADD r4,r4,r6
  MOVI r6,64
  MOVI r7,0
  CALL @nheap_add
  CMP r1,r0
  JMP[NE] @die
  ADDI r10,r10,1
  JMP @add1_2m
add1_2m_done:

  ; compact node 1: 1 GiB of 2 MiB extents -> one 1 GiB page,
  ; and its 4K run -> one 2 MiB page
  LA r1,#CTX
  MOVI r2,1
  CALL @nheap_compact
  CMP r1,r0
  JMP[NE] @die
  LA r1,#CTX
  MOVI r2,1
  MOVI r3,0
  MOVI r4,0
  MOVI r5,0
  CALL @t_stat
  LA r1,#CTX
  MOVI r2,1
  MOVI r3,1
  MOVI r4,1
  MOVI r5,1
  CALL @t_stat
  LA r1,#CTX
  MOVI r2,1
  MOVI r3,2
  MOVI r4,1
  MOVI r5,1
  CALL @t_stat

  ; allocate the promoted 1 GiB page from node 1
  LA r1,#CTX
  MOVI r2,1
  MOVI r3,2
  MOVI r4,1
  MOVI r5,0
  LA r6,#ABUF
  CALL @nheap_alloc
  CMP r1,r0
  JMP[NE] @die

  ; counters: node 0 free 0, node 1 free 2 MiB (the extra 2 MiB extent)
  LA r1,#CTX
  MOVI r2,0
  LA r3,#CNTOUT
  CALL @nheap_counter_get
  CMP r1,r0
  JMP[NE] @die
  LA r1,#CNTOUT
  LD r1,r1,0
  MOVI r2,0
  CALL @t_eq
  LA r1,#CTX
  MOVI r2,1
  LA r3,#CNTOUT
  CALL @nheap_counter_get
  CMP r1,r0
  JMP[NE] @die
  LA r1,#CNTOUT
  LD r1,r1,0
  LA r2,0x200000
  CALL @t_eq

  MOVI r1,79
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

; r1=ctx r2=node r3=size r4=expected pages r5=expected extents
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

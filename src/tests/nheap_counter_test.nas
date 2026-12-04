; nheap_counter_test.nas - per-node 64-bit free/used/high-water counters.
;
; Proves the optional counters track additions, allocations and frees exactly,
; including a 4 GiB+ node base, and that disabling counters leaves the
; allocator working.  The gate expects exactly `O`.

.org 0
JMP @main

.include "../lib/nheap.nas"

ctx:
.word 0,0,0,0,0,0,0,0
cnt:
.word 0,0,0,0,0,0
.word 0,0,0,0,0,0
cntout:
.word 0,0,0,0,0,0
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
.word 0,0,0,0,0,0,0,0
lists:
.word 0,0,0,0,0,0
abuf:
.word 0,0
bbuf:
.word 0,0

main:
  MOVI r13,1
  MOVI r14,0x6000

  LA r1,@ctx
  LA r2,@descs
  MOVI r3,64
  LA r4,@lists
  MOVI r5,6
  MOVI r6,2
  CALL @nheap_init
  LA r1,@ctx
  LA r2,@cnt
  MOVI r3,2
  CALL @nheap_counters
  CMP r1,r0
  JMP[NE] @die

  ; node 0: 4096 x 4 KiB = 16 MiB at 0
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,0
  MOVI r5,0
  MOVI r6,4096
  MOVI r7,0
  CALL @nheap_add
  CMP r1,r0
  JMP[NE] @die
  ; node 1: 1024 x 2 MiB = 2 GiB at 4 GiB
  LA r1,@ctx
  MOVI r2,1
  MOVI r3,1
  MOVI r4,0
  MOVI r5,1
  MOVI r6,1024
  MOVI r7,0
  CALL @nheap_add
  CMP r1,r0
  JMP[NE] @die

  LA r1,@ctx
  MOVI r2,0
  LA r3,@cntout
  CALL @nheap_counter_get
  CMP r1,r0
  JMP[NE] @die
  LA r1,@cntout
  LD r1,r1,0
  LA r2,0x1000000
  CALL @t_eq
  LA r1,@cntout
  LD r1,r1,2
  MOVI r2,0
  CALL @t_eq
  LA r1,@cntout
  LD r1,r1,4
  MOVI r2,0
  CALL @t_eq

  LA r1,@ctx
  MOVI r2,1
  LA r3,@cntout
  CALL @nheap_counter_get
  CMP r1,r0
  JMP[NE] @die
  LA r1,@cntout
  LD r1,r1,0
  LA r2,0x80000000
  CALL @t_eq
  LA r1,@cntout
  LD r1,r1,1
  MOVI r2,0
  CALL @t_eq
  LA r1,@cntout
  LD r1,r1,2
  MOVI r2,0
  CALL @t_eq

  ; allocate 4 x 4 KiB from node 0
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,4
  MOVI r5,0
  LA r6,@abuf
  CALL @nheap_alloc
  CMP r1,r0
  JMP[NE] @die
  ; free = 16 MiB - 16 KiB, used = 16 KiB, high = 16 KiB
  LA r1,@ctx
  MOVI r2,0
  LA r3,@cntout
  CALL @nheap_counter_get
  LA r1,@cntout
  LD r1,r1,0
  LA r2,0xFFC000
  CALL @t_eq
  LA r1,@cntout
  LD r1,r1,2
  MOVI r2,0x4000
  CALL @t_eq
  LA r1,@cntout
  LD r1,r1,4
  MOVI r2,0x4000
  CALL @t_eq

  ; allocate 8 x 4 KiB
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,8
  MOVI r5,0
  LA r6,@bbuf
  CALL @nheap_alloc
  CMP r1,r0
  JMP[NE] @die
  LA r1,@ctx
  MOVI r2,0
  LA r3,@cntout
  CALL @nheap_counter_get
  LA r1,@cntout
  LD r1,r1,2
  MOVI r2,0xC000
  CALL @t_eq
  LA r1,@cntout
  LD r1,r1,4
  MOVI r2,0xC000
  CALL @t_eq

  ; free the first 4 pages: free=16MiB-32KiB, used=32KiB, high=48KiB
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,0
  LA r4,@abuf
  LD r4,r4,0
  LA r5,@abuf
  LD r5,r5,1
  MOVI r6,4
  MOVI r7,0
  CALL @nheap_free
  CMP r1,r0
  JMP[NE] @die
  LA r1,@ctx
  MOVI r2,0
  LA r3,@cntout
  CALL @nheap_counter_get
  LA r1,@cntout
  LD r1,r1,0
  LA r2,0xFF8000
  CALL @t_eq
  LA r1,@cntout
  LD r1,r1,2
  MOVI r2,0x8000
  CALL @t_eq
  LA r1,@cntout
  LD r1,r1,4
  MOVI r2,0xC000
  CALL @t_eq

  ; disable counters: read fails, allocator still works
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,2
  CALL @nheap_counters
  LA r1,@ctx
  MOVI r2,0
  LA r3,@cntout
  CALL @nheap_counter_get
  CMP r1,r0
  JMP[EQ] @die
  LA r1,@ctx
  MOVI r2,0
  MOVI r3,0
  MOVI r4,16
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

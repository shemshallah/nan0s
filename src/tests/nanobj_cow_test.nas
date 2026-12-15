; nanobj_cow_test.nas - shared references and COW object divergence.
;
; Parent object: class 9, four-word payload.  nobj_ref shares it (refs 2);
; a write through the shared capability is visible through the parent.
; nobj_cow copies class/size/payload into a fresh object with its own id and
; generation.  The child diverges in both directions, revoking the child
; leaves the parent live, and the last release frees both slots.
; Prints O on success, F on failure, then HALT.

.org 0
JMP @main
.include "../lib/nanobj.nas"

main:
  MOVI r13,1
  LA r14,@t_stack
  CALL @nobj_init

  ; parent = create(class 9, 4 words)
  MOVI r1,9
  MOVI r2,4
  CALL @nobj_create
  CMP r1,r0
  JMP[EQ] @fail
  ST r1,r0,@t_parent

  ; payload 0x101,0x102,0x103,0x104
  LA r5,@t_wbuf
  MOVI r6,0x101
  ST r6,r5,0
  MOVI r6,0x102
  ST r6,r5,1
  MOVI r6,0x103
  ST r6,r5,2
  MOVI r6,0x104
  ST r6,r5,3
  LD r1,r0,@t_parent
  LA r2,@t_wbuf
  MOVI r3,0
  MOVI r4,4
  CALL @nobj_write
  MOVI r5,4
  CMP r1,r5
  JMP[NE] @fail

  ; refs(parent) = 1
  LD r1,r0,@t_parent
  CALL @nobj_refs
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail

  ; shared = ref(parent): same cap word, refs = 2
  LD r1,r0,@t_parent
  CALL @nobj_ref
  CMP r1,r0
  JMP[EQ] @fail
  ST r1,r0,@t_shared
  LD r2,r0,@t_parent
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r0,@t_shared
  CALL @nobj_refs
  MOVI r2,2
  CMP r1,r2
  JMP[NE] @fail

  ; write 0x202 at offset 1 through the shared cap; parent sees it
  LA r5,@t_wbuf
  MOVI r6,0x202
  ST r6,r5,0
  LD r1,r0,@t_shared
  LA r2,@t_wbuf
  MOVI r3,1
  MOVI r4,1
  CALL @nobj_write
  MOVI r5,1
  CMP r1,r5
  JMP[NE] @fail
  LD r1,r0,@t_parent
  LA r2,@t_rbuf
  MOVI r3,0
  MOVI r4,4
  CALL @nobj_read
  MOVI r5,4
  CMP r1,r5
  JMP[NE] @fail
  LA r5,@t_rbuf
  LD r6,r5,1
  MOVI r4,0x202
  CMP r6,r4
  JMP[NE] @fail

  ; release shared: refs(parent) = 1, parent stays live
  LD r1,r0,@t_shared
  CALL @nobj_release
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r0,@t_parent
  CALL @nobj_refs
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail

  ; child = cow(parent): distinct cap, generation 1, refs 1
  LD r1,r0,@t_parent
  CALL @nobj_cow
  CMP r1,r0
  JMP[EQ] @fail
  ST r1,r0,@t_child
  LD r2,r0,@t_parent
  CMP r1,r2
  JMP[EQ] @fail
  SHR r2,r1,8
  MOVI r3,0xFF
  BOOL.8 r2,r2,r3
  MOVI r3,1
  CMP r2,r3
  JMP[NE] @fail
  LD r1,r0,@t_parent
  CALL @nobj_refs
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail
  LD r1,r0,@t_child
  CALL @nobj_refs
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail

  ; the COW payload equals the parent at the fork point
  LD r1,r0,@t_child
  LA r2,@t_rbuf
  MOVI r3,0
  MOVI r4,4
  CALL @nobj_read
  MOVI r5,4
  CMP r1,r5
  JMP[NE] @fail
  LA r5,@t_rbuf
  LD r6,r5,0
  MOVI r4,0x101
  CMP r6,r4
  JMP[NE] @fail
  LD r6,r5,1
  MOVI r4,0x202
  CMP r6,r4
  JMP[NE] @fail
  LD r6,r5,2
  MOVI r4,0x103
  CMP r6,r4
  JMP[NE] @fail
  LD r6,r5,3
  MOVI r4,0x104
  CMP r6,r4
  JMP[NE] @fail

  ; child write 0x909 at offset 0; parent keeps 0x101
  LA r5,@t_wbuf
  MOVI r6,0x909
  ST r6,r5,0
  LD r1,r0,@t_child
  LA r2,@t_wbuf
  MOVI r3,0
  MOVI r4,1
  CALL @nobj_write
  MOVI r5,1
  CMP r1,r5
  JMP[NE] @fail
  LD r1,r0,@t_child
  LA r2,@t_rbuf
  MOVI r3,0
  MOVI r4,1
  CALL @nobj_read
  MOVI r5,1
  CMP r1,r5
  JMP[NE] @fail
  LA r5,@t_rbuf
  LD r6,r5,0
  MOVI r4,0x909
  CMP r6,r4
  JMP[NE] @fail
  LD r1,r0,@t_parent
  LA r2,@t_rbuf
  MOVI r3,0
  MOVI r4,1
  CALL @nobj_read
  MOVI r5,1
  CMP r1,r5
  JMP[NE] @fail
  LA r5,@t_rbuf
  LD r6,r5,0
  MOVI r4,0x101
  CMP r6,r4
  JMP[NE] @fail

  ; parent write 0x707 at offset 3; child keeps 0x104
  LA r5,@t_wbuf
  MOVI r6,0x707
  ST r6,r5,0
  LD r1,r0,@t_parent
  LA r2,@t_wbuf
  MOVI r3,3
  MOVI r4,1
  CALL @nobj_write
  MOVI r5,1
  CMP r1,r5
  JMP[NE] @fail
  LD r1,r0,@t_child
  LA r2,@t_rbuf
  MOVI r3,3
  MOVI r4,1
  CALL @nobj_read
  MOVI r5,1
  CMP r1,r5
  JMP[NE] @fail
  LA r5,@t_rbuf
  LD r6,r5,0
  MOVI r4,0x104
  CMP r6,r4
  JMP[NE] @fail

  ; revoke child: generation 2, old child cap stale, parent still live
  LD r1,r0,@t_child
  CALL @nobj_revoke
  CMP r1,r0
  JMP[EQ] @fail
  ST r1,r0,@t_child2
  SHR r2,r1,8
  MOVI r3,0xFF
  BOOL.8 r2,r2,r3
  MOVI r3,2
  CMP r2,r3
  JMP[NE] @fail
  LD r1,r0,@t_child
  LA r2,@t_rbuf
  MOVI r3,0
  MOVI r4,1
  CALL @nobj_read
  LA r5,0xFFFFFFFF
  CMP r1,r5
  JMP[NE] @fail
  LD r1,r0,@t_child2
  LA r2,@t_rbuf
  MOVI r3,0
  MOVI r4,1
  CALL @nobj_read
  MOVI r5,1
  CMP r1,r5
  JMP[NE] @fail
  LA r5,@t_rbuf
  LD r6,r5,0
  MOVI r4,0x909
  CMP r6,r4
  JMP[NE] @fail
  LD r1,r0,@t_parent
  CALL @nobj_refs
  MOVI r2,1
  CMP r1,r2
  JMP[NE] @fail

  ; forged capabilities are rejected by every new call
  LA r1,0xCAFFFFFF
  CALL @nobj_ref
  CMP r1,r0
  JMP[NE] @fail
  LA r1,0xCA000100
  CALL @nobj_refs
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[NE] @fail
  LA r1,0xCA000100
  CALL @nobj_cow
  CMP r1,r0
  JMP[NE] @fail

  ; release both live objects; the table is empty again
  LD r1,r0,@t_child2
  CALL @nobj_release
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r0,@t_parent
  CALL @nobj_release
  CMP r1,r0
  JMP[NE] @fail
  LA r3,#NOBJ_TAB
  LD r4,r3,0
  CMP r4,r0
  JMP[NE] @fail
  LD r4,r3,#NOBJ_ENT
  CMP r4,r0
  JMP[NE] @fail

  MOVI r1,79
  PUTC r1
  HALT

fail:
  MOVI r1,70
  PUTC r1
  HALT

t_parent:
.word 0
t_shared:
.word 0
t_child:
.word 0
t_child2:
.word 0
t_wbuf:
.word 0
t_rbuf:
.word 0,0,0,0
t_stack:
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

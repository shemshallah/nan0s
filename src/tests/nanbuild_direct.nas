; nanbuild_direct.nas - direct R2 image-replication probe.
;
; Boots as the product guest on the primary master, copies the complete
; signed product image from the primary slave back onto the primary master,
; verifies every sector, prints NANBUILD OK and halts.  No GUI or keyboard.
.org 0
JMP @main
.equ DSTACK 0x1F0000
.include "../lib/ata.nas"
.include "../lib/bootbuild.nas"
main:
MOVI r13,1
LA r14,#DSTACK
MOVI r1,0xF0
ST r1,r0,@sb_src_drive
MOVI r1,0xE0
ST r1,r0,@sb_dst_drive
MOVI r1,1
ST r1,r0,@sb_allow_master
CALL @sb_build
HALT
tk_id:
.word 0
vc_puts:
RET
term_draw:
RET

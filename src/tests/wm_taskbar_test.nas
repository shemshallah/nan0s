; wm_taskbar_test: a visible taskbar index must select the matching live slot,
; even after an earlier slot has been closed.
.org 8192
JMP @entry
.include "../lib/fb.nas"
.include "../lib/fbtext.nas"
.include "../lib/font7.nas"
.include "../lib/wm.nas"
kt:
.word @k_nop,@k_draw,@k_nop,@k_nop
.word @k_nop,@k_draw,@k_nop,@k_nop
.word @k_nop,@k_draw,@k_nop,@k_nop
k_nop:
RET
k_draw:
ST r15,r14,0
ADD r14,r14,r13
SHL r5,r1,5
MOVI r6,#WTL
MOVHI r6,#WTH
ADD r5,r5,r6
LD r1,r5,#W_X
MOVI r6,2
ADD r1,r1,r6
LD r2,r5,#W_Y
MOVI r6,18
ADD r2,r2,r6
LD r3,r5,#W_W
MOVI r6,4
SUB r3,r3,r6
LD r4,r5,#W_H
MOVI r6,20
SUB r4,r4,r6
MOVI r5,#C_BODY
CALL @wm_rect
SUB r14,r14,r13
LD r15,r14,0
RET
entry:
MOVI r13,1
MOVI r14,#STKL
MOVHI r14,#STKH
MOVI r1,480
MOVI r2,640
SHL r2,r2,16
ADD r1,r1,r2
CALL @fb_init_mode
CALL @wm_init
MOVI r1,0
MOVI r2,40
MOVI r3,40
MOVI r4,300
MOVI r5,200
MOVI r6,@ta
CALL @wm_open
MOVI r1,0
MOVI r2,120
MOVI r3,100
MOVI r4,320
MOVI r5,220
MOVI r6,@tb
CALL @wm_open
MOVI r1,0
MOVI r2,200
MOVI r3,160
MOVI r4,280
MOVI r5,180
MOVI r6,@tc
CALL @wm_open
; Close the middle slot. The dock now shows visible 0 = slot 0 and
; visible 1 = slot 2.
MOVI r1,1
CALL @wm_close
; Raise visible 0 (slot 0) first, so slot 2 is no longer focused.
MOVI r1,0
CALL @wm_taskbar_select
CALL @wm_top
CMP r1,r0
JMP[NE] @fail
; Selecting visible 1 must raise slot 2, not dead slot 1.
MOVI r1,1
CALL @wm_taskbar_select
CALL @wm_top
MOVI r2,2
CMP r1,r2
JMP[NE] @fail
; Selecting visible 0 must raise slot 0 again.
MOVI r1,0
CALL @wm_taskbar_select
CALL @wm_top
CMP r1,r0
JMP[NE] @fail
MOVI r1,80
PUTC r1
MOVI r1,65
PUTC r1
MOVI r1,83
PUTC r1
MOVI r1,83
PUTC r1
MOVI r1,10
PUTC r1
HALT
fail:
MOVI r1,70
PUTC r1
MOVI r1,65
PUTC r1
MOVI r1,73
PUTC r1
MOVI r1,76
PUTC r1
MOVI r1,10
PUTC r1
HALT
ta:
.str "One"
tb:
.str "Two"
tc:
.str "Three"

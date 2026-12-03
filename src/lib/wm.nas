; wm.nas - NaN/0S window manager, pure NaN16 (r25: 32-word records, 8192-word buffers, clipped rects, NaNGlyph titles, enlarge). Verified by src/tests/wm_test.nas.
; Needs fb.nas (fb_w, fb_h, FBFILL/FBCOPY) and fbtext.nas+font7.nas (fb_char7, fb_text7). r0=0, r13=1, r14=software stack (grows up).
; Window table: 8 windows x 32 words at WT. Z-order list ZO (bottom..top); focus = top.
;   0 ALIVE 1 X 2 Y 3 W 4 H 5 TITLE 6 KIND 7..14 A0..A7 (app words) 15 FLAGS (bit0 = enlarged) 16..19 saved X Y W H
; Each window owns an 8192-word private buffer at 0x40000 + id*8192 (up to 128 cols x 64 rows of cells).
; Kind table @kt: 4 words per kind = init, draw, key, tick (code addresses, called by CALLR).
;   init(r1=id)  draw(r1=id) body redraw  key(r1=id,r3=key)  tick(r1=id)
; Geometry: silver bevel, title cap, body origin (x+2,y+18), safe body size (w-4,h-24).
.equ WT 0x58000
.equ WTL 0x8000
.equ WTH 5
.equ ZO 0x58100
.equ ZOL 0x8100
.equ ZOH 5
.equ STK 0x59000
.equ STKL 0x9000
.equ STKH 5
.equ MAXW 8
.equ TB 15
.equ TOPH 17
.equ W_ALIVE 0
.equ W_X 1
.equ W_Y 2
.equ W_W 3
.equ W_H 4
.equ W_TITLE 5
.equ W_KIND 6
.equ W_A0 7
.equ W_A1 8
.equ W_A2 9
.equ W_A3 10
.equ W_A4 11
.equ W_A5 12
.equ W_A6 13
.equ W_A7 14
.equ W_FLAGS 15
.equ W_SX 16
.equ W_SY 17
.equ W_SW 18
.equ W_SH 19
.equ C_DESK 18
.equ C_BAR 28
.equ C_FOC 30
.equ C_BLUR 31
.equ C_TITLE_F 1
.equ C_TITLE_B 8
.equ C_BODY 29
.equ C_TXT 15
.equ C_YEL 14
.equ C_CLOSE 4
.equ C_ENL 2
.equ C_SHADOW 21
.equ C_SHADOW_NEAR 22
.equ C_CHROME 23
.equ C_CHROME_IDLE 24
.equ C_CHROME_EDGE 25
.equ C_CONTROL 26
.equ C_CONTROL_CLOSE 27
.equ C_DOCK 28
.equ C_SURFACE 19
.equ C_DIVIDER 8
.equ C_ACCENT 30
.equ C_TASK 23
.equ C_INACTIVE 24
.equ C_SILVER_HI 30
.equ C_SILVER_LO 31
.equ C_BEVEL_DARK 32
.equ C_BEVEL_LIGHT 33
.equ C_DOCK_EDGE 35
.equ C_TITLE_LO 36
.equ TASKH 29
.equ TASK_X 144
.equ TASK_PITCH 110
.equ TASK_WIDTH 100
.equ TASK_LABEL_MAX 10
.equ WM_MIN 2
.equ WM_CLOSE_X 24
.equ WM_CTL_W 24
.equ WM_MAX_X 48
.equ WM_MIN_X 72
; ---- rect (clipped to the screen): r1=x r2=y r3=w r4=h r5=colour ; clobbers r1-r8 ----
wm_rect:
; Reject empty rectangles and clip signed origins before forming a VRAM address.
CMP r3,r0
RET[LE]
CMP r4,r0
RET[LE]
SHR r6,r1,31
CMP r6,r0
JMP[EQ] @wr_left_ok
ADD r3,r3,r1
MOVI r1,0
wr_left_ok:
SHR r6,r2,31
CMP r6,r0
JMP[EQ] @wr_top_ok
ADD r4,r4,r2
MOVI r2,0
wr_top_ok:
CMP r3,r0
RET[LE]
CMP r4,r0
RET[LE]
LD r6,r0,@fb_w
CMP r1,r6
RET[GE]
ADD r7,r1,r3
CMP r7,r6
JMP[LE] @wr_xok
SUB r3,r6,r1
wr_xok:
LD r6,r0,@fb_h
CMP r2,r6
RET[GE]
ADD r7,r2,r4
CMP r7,r6
JMP[LE] @wr_yok
SUB r4,r6,r2
wr_yok:
CMP r3,r0
RET[LE]
CMP r4,r0
RET[LE]
; Intersect with the repair clip before forming any scanline address.
; CMPS gives signed predicates, so a rectangle wholly outside the clip exits
; instead of wrapping to a huge unsigned size.
LD r6,r0,@fb_clip_on
CMP r6,r0
JMP[EQ] @wr_noclip
ADD r7,r1,r3
ADD r8,r2,r4
LD r6,r0,@fb_clip_x0
CMPS r7,r6
RET[LE]
LD r6,r0,@fb_clip_x1
CMPS r1,r6
RET[GE]
LD r6,r0,@fb_clip_y0
CMPS r8,r6
RET[LE]
LD r6,r0,@fb_clip_y1
CMPS r2,r6
RET[GE]
LD r6,r0,@fb_clip_x0
CMPS r1,r6
ADD[LT] r1,r6,r0
LD r6,r0,@fb_clip_x1
CMPS r7,r6
ADD[GT] r7,r6,r0
SUB r3,r7,r1
LD r6,r0,@fb_clip_y0
CMPS r2,r6
ADD[LT] r2,r6,r0
LD r6,r0,@fb_clip_y1
CMPS r8,r6
ADD[GT] r8,r6,r0
SUB r4,r8,r2
wr_noclip:
ST r15,r0,@wr_damage_ret
ST r5,r0,@wr_damage_color
CALL @fb_damage
LD r5,r0,@wr_damage_color
LD r15,r0,@wr_damage_ret
LD r6,r0,@fb_w
MUL r6,r2,r6
ADD r6,r6,r1
LD r7,r0,@fb_scene_offset
ADD r6,r6,r7
wr_loop:
CMP r4,r0
RET[EQ]
FBFILL r3,r6,r5
LD r7,r0,@fb_w
ADD r6,r6,r7
SUB r4,r4,r13
JMP @wr_loop
wr_damage_ret:
.word 0
wr_damage_color:
.word 0
; Native circular silhouettes: 8px nominal radius on full panels,
; 5px nominal radius on title caps and controls. Symmetric scanline spans,
; no background erasure, and all writes pass through clipped wm_rect.
; r1=x r2=y r3=w r4=h r5=color; preserves r9-r14.
wm_round:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@rr_x
ST r2,r0,@rr_y
ST r3,r0,@rr_w
ST r4,r0,@rr_h
ST r5,r0,@rr_c
MOVI r6,8
CMP r3,r6
JMP[LE] @rr_plain
MOVI r6,6
CMP r4,r6
JMP[LE] @rr_plain
MOVI r6,20
CMP r3,r6
JMP[LT] @rr_small
CMP r4,r6
JMP[LT] @rr_small
MOVI r6,6
MOVI r7,@rr_large_profile
JMP @rr_profile
rr_small:
MOVI r6,3
MOVI r7,@rr_small_profile
rr_profile:
ST r6,r0,@rr_n
ST r7,r0,@rr_profile_ptr
ADD r2,r2,r6
SHL r6,r6,1
SUB r4,r4,r6
CALL @wm_rect
ST r0,r0,@rr_i
rr_band:
LD r6,r0,@rr_i
LD r7,r0,@rr_n
CMP r6,r7
JMP[GE] @rr_done
LD r7,r0,@rr_profile_ptr
ADD r7,r7,r6
LD r7,r7,0
ST r7,r0,@rr_inset
LD r1,r0,@rr_x
ADD r1,r1,r7
LD r2,r0,@rr_y
ADD r2,r2,r6
LD r3,r0,@rr_w
SHL r7,r7,1
SUB r3,r3,r7
MOVI r4,1
LD r5,r0,@rr_c
CALL @wm_rect
LD r7,r0,@rr_inset
LD r1,r0,@rr_x
ADD r1,r1,r7
LD r2,r0,@rr_y
LD r6,r0,@rr_h
ADD r2,r2,r6
LD r6,r0,@rr_i
SUB r2,r2,r6
SUB r2,r2,r13
LD r3,r0,@rr_w
SHL r7,r7,1
SUB r3,r3,r7
MOVI r4,1
LD r5,r0,@rr_c
CALL @wm_rect
LD r6,r0,@rr_i
ADD r6,r6,r13
ST r6,r0,@rr_i
JMP @rr_band
rr_plain:
CALL @wm_rect
rr_done:
SUB r14,r14,r13
LD r15,r14,0
RET
rr_large_profile:
.word 6,4,3,2,1,1
rr_small_profile:
.word 4,2,1
rr_x:
.word 0
rr_y:
.word 0
rr_w:
.word 0
rr_h:
.word 0
rr_c:
.word 0
rr_n:
.word 0
rr_i:
.word 0
rr_profile_ptr:
.word 0
rr_inset:
.word 0
; ---- puthex: r1=x r2=y r3=value r4=ndigits r5=colour ; clobbers r1-r9 ----
wm_puthex:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,@ph_y
ST r3,r0,@ph_v
ST r4,r0,@ph_n
ST r5,r0,@ph_c
SUB r6,r4,r13
MOVI r7,8
MUL r6,r6,r7
ADD r1,r1,r6
ST r1,r0,@ph_x
ph_loop:
LD r4,r0,@ph_n
CMP r4,r0
JMP[EQ] @ph_done
SUB r4,r4,r13
ST r4,r0,@ph_n
LD r3,r0,@ph_v
MOVI r5,15
BOOL.8 r6,r3,r5
SHR r3,r3,4
ST r3,r0,@ph_v
MOVI r5,10
CMP r6,r5
JMP[LT] @ph_dec
MOVI r5,55
JMP @ph_ch
ph_dec:
MOVI r5,48
ph_ch:
ADD r3,r6,r5
LD r1,r0,@ph_x
LD r2,r0,@ph_y
LD r4,r0,@ph_c
CALL @fb_char7
LD r1,r0,@ph_x
MOVI r5,8
SUB r1,r1,r5
ST r1,r0,@ph_x
JMP @ph_loop
ph_done:
SUB r14,r14,r13
LD r15,r14,0
RET
ph_x:
.word 0
ph_y:
.word 0
ph_v:
.word 0
ph_n:
.word 0
ph_c:
.word 0
; ---- wm_wbase: r1=id -> r1=address of window record ----
wm_wbase:
SHL r1,r1,5
MOVI r2,#WTL
MOVHI r2,#WTH
ADD r1,r1,r2
RET
; ---- wm_vbuf: r1=id -> r1=address of window private buffer (0x40000 + id*8192) ----
wm_vbuf:
SHL r1,r1,13
MOVI r2,0
MOVHI r2,4
ADD r1,r1,r2
RET
; ---- wm_init: clear table ----
wm_init:
MOVI r1,#WTL
MOVHI r1,#WTH
MOVI r2,0
MOVI r3,256
BFILL r1,r2,r3
ST r0,r0,@wm_zn
ST r0,r0,@wm_full_paints
ST r0,r0,@wm_one_paints
ST r0,r0,@wm_defer_paint
ST r0,r0,@wm_batch_enabled
ST r0,r0,@wm_tick_overlay
ST r0,r0,@wm_notice_ticks
ST r0,r0,@wm_theme
MOVI r1,#C_DESK
ST r1,r0,@wm_theme_desk
MOVI r1,#C_ACCENT
ST r1,r0,@wm_theme_accent
MOVI r1,#C_TITLE_F
ST r1,r0,@wm_theme_title
RET
; ---- wm_kcall: r1=id r2=slot r3=arg ; dispatch to the window kind ----
wm_kcall:
ST r15,r14,0
ADD r14,r14,r13
SHL r5,r1,5
MOVI r6,#WTL
MOVHI r6,#WTH
ADD r5,r5,r6
LD r6,r5,#W_KIND
SHL r6,r6,2
ADD r6,r6,r2
MOVI r7,@kt
ADD r6,r6,r7
LD r6,r6,0
CALLR r6
SUB r14,r14,r13
LD r15,r14,0
RET
; ---- z-order ----
; wm_zpush r1=id
wm_zpush:
LD r2,r0,@wm_zn
MOVI r3,#ZOL
MOVHI r3,#ZOH
ADD r3,r3,r2
ST r1,r3,0
ADD r2,r2,r13
ST r2,r0,@wm_zn
RET
; wm_zremove r1=id (no-op if absent)
wm_zremove:
LD r2,r0,@wm_zn
MOVI r3,0
zr_find:
CMP r3,r2
RET[GE]
MOVI r4,#ZOL
MOVHI r4,#ZOH
ADD r4,r4,r3
LD r5,r4,0
CMP r5,r1
JMP[EQ] @zr_shift
ADD r3,r3,r13
JMP @zr_find
zr_shift:
ADD r6,r3,r13
CMP r6,r2
JMP[GE] @zr_done
MOVI r4,#ZOL
MOVHI r4,#ZOH
ADD r4,r4,r6
LD r5,r4,0
SUB r4,r4,r13
ST r5,r4,0
ADD r3,r3,r13
JMP @zr_shift
zr_done:
SUB r2,r2,r13
ST r2,r0,@wm_zn
RET
; wm_top -> r1=id of focused window or 0xFFFF
wm_top:
LD r2,r0,@wm_zn
CMP r2,r0
JMP[EQ] @zt_none
SUB r2,r2,r13
MOVI r3,#ZOL
MOVHI r3,#ZOH
ADD r3,r3,r2
LD r1,r3,0
RET
zt_none:
MOVI r1,0xFFFF
RET
; wm_paint_one r1=id: paint one live, non-minimized window without the
; desktop or other windows.  Focus changes use this to avoid wm_draw_all.
wm_paint_one:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@pw_id
MOVI r2,#MAXW
CMP r1,r2
JMP[GE] @pw_done
CALL @wm_wbase
LD r2,r1,#W_ALIVE
CMP r2,r0
JMP[EQ] @pw_done
LD r2,r1,#W_FLAGS
MOVI r3,#WM_MIN
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @pw_done
LD r1,r0,@wm_one_paints
ADD r1,r1,r13
ST r1,r0,@wm_one_paints
LD r1,r0,@pw_id
CALL @wm_draw_window
pw_done:
SUB r14,r14,r13
LD r15,r14,0
RET
pw_id:
.word 0
; wm_raise r1=id -> to top, repaint only the raised window and taskbar
wm_raise:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@rz_id
; Never insert a closed or out-of-range slot into the visible stack.
MOVI r2,#MAXW
CMP r1,r2
JMP[GE] @rz_done
CALL @wm_wbase
LD r2,r1,#W_ALIVE
CMP r2,r0
JMP[EQ] @rz_done
; A click on the already focused, visible window changes nothing.
LD r2,r1,#W_FLAGS
MOVI r3,#WM_MIN
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @rz_restore
CALL @wm_top
LD r2,r0,@rz_id
CMP r1,r2
JMP[EQ] @rz_done
rz_restore:
LD r1,r0,@rz_id
CALL @wm_wbase
ST r1,r0,@rz_b
; A minimized window was fully invisible and needs a complete paint.
LD r2,r1,#W_FLAGS
MOVI r3,#WM_MIN
BOOL.8 r2,r2,r3
ST r2,r0,@rz_wasmin
LD r2,r1,#W_FLAGS
MOVI r3,0xFFFD
BOOL.8 r2,r2,r3
ST r2,r1,#W_FLAGS
LD r2,r0,@rz_wasmin
CMP r2,r0
JMP[NE] @rz_full
; Target bounds with the same six-pixel shadow margin the frame draws.
LD r1,r0,@rz_b
LD r2,r1,#W_X
MOVI r3,6
SUB r2,r2,r3
ST r2,r0,@rz_tx0
LD r2,r1,#W_Y
MOVI r3,6
SUB r2,r2,r3
ST r2,r0,@rz_ty0
LD r2,r1,#W_X
LD r3,r1,#W_W
ADD r2,r2,r3
MOVI r3,6
ADD r2,r2,r3
ST r2,r0,@rz_tx1
LD r2,r1,#W_Y
LD r3,r1,#W_H
ADD r2,r2,r3
MOVI r3,6
ADD r2,r2,r3
ST r2,r0,@rz_ty1
; Find this slot in the old z-order; only windows above it can have hidden
; any of its pixels.
ST r0,r0,@rz_j
LD r2,r0,@wm_zn
rz_scan:
LD r3,r0,@rz_j
CMP r3,r2
JMP[GE] @rz_full
MOVI r4,#ZOL
MOVHI r4,#ZOH
ADD r4,r4,r3
LD r4,r4,0
LD r5,r0,@rz_id
CMP r4,r5
JMP[EQ] @rz_scan_done
ADD r3,r3,r13
ST r3,r0,@rz_j
JMP @rz_scan
rz_scan_done:
ST r0,r0,@rz_any
rz_above:
LD r3,r0,@rz_j
ADD r3,r3,r13
ST r3,r0,@rz_j
LD r2,r0,@wm_zn
CMP r3,r2
JMP[GE] @rz_above_done
MOVI r4,#ZOL
MOVHI r4,#ZOH
ADD r4,r4,r3
LD r4,r4,0
SHL r5,r4,5
MOVI r6,#WTL
MOVHI r6,#WTH
ADD r5,r5,r6
; Above-window bounds, including its shadow.
LD r7,r5,#W_X
MOVI r8,6
SUB r7,r7,r8
ST r7,r0,@rz_bx0
LD r8,r5,#W_W
ADD r7,r7,r8
MOVI r8,12
ADD r7,r7,r8
ST r7,r0,@rz_bx1
LD r7,r5,#W_Y
MOVI r8,6
SUB r7,r7,r8
ST r7,r0,@rz_by0
LD r8,r5,#W_H
ADD r7,r7,r8
MOVI r8,12
ADD r7,r7,r8
ST r7,r0,@rz_by1
; Intersection with the target rectangle.
LD r7,r0,@rz_tx0
LD r8,r0,@rz_bx0
CMPS r7,r8
ADD[LT] r7,r8,r0
ST r7,r0,@rz_ix0
LD r7,r0,@rz_tx1
LD r8,r0,@rz_bx1
CMPS r7,r8
ADD[GT] r7,r8,r0
ST r7,r0,@rz_ix1
LD r8,r0,@rz_ix0
CMPS r7,r8
JMP[LE] @rz_above
LD r7,r0,@rz_ty0
LD r8,r0,@rz_by0
CMPS r7,r8
ADD[LT] r7,r8,r0
ST r7,r0,@rz_iy0
LD r7,r0,@rz_ty1
LD r8,r0,@rz_by1
CMPS r7,r8
ADD[GT] r7,r8,r0
ST r7,r0,@rz_iy1
LD r8,r0,@rz_iy0
CMPS r7,r8
JMP[LE] @rz_above
; Union the intersections into one repair rectangle.
LD r3,r0,@rz_any
CMP r3,r0
JMP[NE] @rz_union
LD r3,r0,@rz_ix0
ST r3,r0,@rz_cx0
LD r3,r0,@rz_iy0
ST r3,r0,@rz_cy0
LD r3,r0,@rz_ix1
ST r3,r0,@rz_cx1
LD r3,r0,@rz_iy1
ST r3,r0,@rz_cy1
MOVI r3,1
ST r3,r0,@rz_any
JMP @rz_above
rz_union:
LD r7,r0,@rz_cx0
LD r8,r0,@rz_ix0
CMPS r7,r8
ADD[GT] r7,r8,r0
ST r7,r0,@rz_cx0
LD r7,r0,@rz_cy0
LD r8,r0,@rz_iy0
CMPS r7,r8
ADD[GT] r7,r8,r0
ST r7,r0,@rz_cy0
LD r7,r0,@rz_cx1
LD r8,r0,@rz_ix1
CMPS r7,r8
ADD[LT] r7,r8,r0
ST r7,r0,@rz_cx1
LD r7,r0,@rz_cy1
LD r8,r0,@rz_iy1
CMPS r7,r8
ADD[LT] r7,r8,r0
ST r7,r0,@rz_cy1
JMP @rz_above
rz_above_done:
LD r1,r0,@rz_id
CALL @wm_zremove
LD r1,r0,@rz_id
CALL @wm_zpush
LD r3,r0,@rz_any
CMP r3,r0
JMP[EQ] @rz_no_paint
LD r1,r0,@rz_cx0
ST r1,r0,@fb_clip_x0
LD r1,r0,@rz_cy0
ST r1,r0,@fb_clip_y0
LD r1,r0,@rz_cx1
ST r1,r0,@fb_clip_x1
LD r1,r0,@rz_cy1
ST r1,r0,@fb_clip_y1
MOVI r1,1
ST r1,r0,@fb_clip_on
LD r1,r0,@rz_id
CALL @wm_paint_one
ST r0,r0,@fb_clip_on
CALL @wm_draw_taskbar
JMP @rz_done
rz_no_paint:
CALL @wm_draw_taskbar
JMP @rz_done
rz_full:
LD r1,r0,@rz_id
CALL @wm_zremove
LD r1,r0,@rz_id
CALL @wm_zpush
ST r0,r0,@fb_clip_on
LD r1,r0,@rz_id
CALL @wm_paint_one
CALL @wm_draw_taskbar
rz_done:
SUB r14,r14,r13
LD r15,r14,0
RET
rz_id:
.word 0
rz_b:
.word 0
rz_wasmin:
.word 0
rz_j:
.word 0
rz_any:
.word 0
rz_tx0:
.word 0
rz_ty0:
.word 0
rz_tx1:
.word 0
rz_ty1:
.word 0
rz_bx0:
.word 0
rz_bx1:
.word 0
rz_by0:
.word 0
rz_by1:
.word 0
rz_ix0:
.word 0
rz_ix1:
.word 0
rz_iy0:
.word 0
rz_iy1:
.word 0
rz_cx0:
.word 0
rz_cy0:
.word 0
rz_cx1:
.word 0
rz_cy1:
.word 0
; wm_cycle: send the bottom window to the top (Tab)
wm_cycle:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,@wm_zn
MOVI r3,2
CMP r2,r3
JMP[LT] @wc_done
MOVI r3,#ZOL
MOVHI r3,#ZOH
LD r1,r3,0
CALL @wm_raise
wc_done:
SUB r14,r14,r13
LD r15,r14,0
RET
; ---- wm_open: r1=kind r2=x r3=y r4=w r5=h r6=title -> r1=id or 0xFFFF ----
wm_open:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@wo_k
ST r2,r0,@wo_x
ST r3,r0,@wo_y
ST r4,r0,@wo_w
ST r5,r0,@wo_h
ST r6,r0,@wo_t
MOVI r7,0
wo_find:
MOVI r8,#MAXW
CMP r7,r8
JMP[GE] @wo_full
SHL r9,r7,5
MOVI r10,#WTL
MOVHI r10,#WTH
ADD r9,r9,r10
LD r10,r9,#W_ALIVE
CMP r10,r0
JMP[EQ] @wo_got
ADD r7,r7,r13
JMP @wo_find
wo_full:
MOVI r1,0xFFFF
SUB r14,r14,r13
LD r15,r14,0
RET
wo_got:
ST r7,r0,@wo_id
MOVI r10,1
ST r10,r9,#W_ALIVE
LD r10,r0,@wo_x
ST r10,r9,#W_X
LD r10,r0,@wo_y
ST r10,r9,#W_Y
LD r10,r0,@wo_w
ST r10,r9,#W_W
LD r10,r0,@wo_h
ST r10,r9,#W_H
LD r10,r0,@wo_t
ST r10,r9,#W_TITLE
LD r10,r0,@wo_k
ST r10,r9,#W_KIND
MOVI r10,0
ST r10,r9,#W_A0
ST r10,r9,#W_A1
ST r10,r9,#W_A2
ST r10,r9,#W_A3
ST r10,r9,#W_A4
ST r10,r9,#W_A5
ST r10,r9,#W_A6
ST r10,r9,#W_A7
ST r10,r9,#W_FLAGS
LD r1,r0,@wo_id
CALL @wm_vbuf
MOVI r2,0
MOVI r3,8192
BFILL r1,r2,r3
LD r1,r0,@wo_id
MOVI r2,0
CALL @wm_kcall
LD r1,r0,@wo_id
CALL @wm_zpush
LD r1,r0,@wm_defer_paint
CMP r1,r0
JMP[NE] @wo_done_paint
LD r1,r0,@wo_id
CALL @wm_paint_one
CALL @wm_draw_taskbar
wo_done_paint:
LD r1,r0,@wo_id
SUB r14,r14,r13
LD r15,r14,0
RET
wo_k:
.word 0
wo_x:
.word 0
wo_y:
.word 0
wo_w:
.word 0
wo_h:
.word 0
wo_t:
.word 0
wo_id:
.word 0
; ---- wm_close: r1=id ----
wm_close:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@wcl_id
CALL @wm_wbase
ST r1,r0,@wcl_b
LD r2,r1,#W_X
MOVI r3,8
SUB r2,r2,r3
ST r2,r0,@wcl_x
LD r2,r1,#W_Y
MOVI r3,8
SUB r2,r2,r3
ST r2,r0,@wcl_y
LD r3,r1,#W_W
MOVI r4,16
ADD r3,r3,r4
ST r3,r0,@wcl_w
LD r4,r1,#W_H
MOVI r5,16
ADD r4,r4,r5
ST r4,r0,@wcl_h
ST r0,r1,#W_ALIVE
ST r0,r1,#W_FLAGS
LD r1,r0,@wcl_id
CALL @wm_zremove
LD r1,r0,@wcl_x
LD r2,r0,@wcl_y
LD r3,r0,@wcl_w
LD r4,r0,@wcl_h
CALL @wm_repair
SUB r14,r14,r13
LD r15,r14,0
RET
wcl_id:
.word 0
wcl_b:
.word 0
wcl_x:
.word 0
wcl_y:
.word 0
wcl_w:
.word 0
wcl_h:
.word 0
; ---- wm_covered: r1=id -> 1 if unsafe to paint directly (hidden/dead/overlapped/modal) ----
wm_covered:
ST r1,r0,@cv_id
LD r2,r0,@wm_tick_overlay
CMP r2,r0
JMP[NE] @cv_yes
MOVI r2,#MAXW
CMP r1,r2
JMP[GE] @cv_yes
SHL r3,r1,5
MOVI r4,#WTL
MOVHI r4,#WTH
ADD r3,r3,r4
LD r4,r3,#W_ALIVE
CMP r4,r0
JMP[EQ] @cv_yes
LD r4,r3,#W_FLAGS
MOVI r5,#WM_MIN
BOOL.8 r4,r4,r5
CMP r4,r0
JMP[NE] @cv_yes
LD r2,r0,@wm_zn
MOVI r3,0
cv_find:
CMP r3,r2
JMP[GE] @cv_yes
MOVI r4,#ZOL
MOVHI r4,#ZOH
ADD r4,r4,r3
LD r5,r4,0
LD r6,r0,@cv_id
CMP r5,r6
JMP[EQ] @cv_found
ADD r3,r3,r13
JMP @cv_find
cv_found:
ST r3,r0,@cv_j
LD r1,r0,@cv_id
SHL r1,r1,5
MOVI r2,#WTL
MOVHI r2,#WTH
ADD r1,r1,r2
ST r1,r0,@cv_a
cv_next:
LD r3,r0,@cv_j
ADD r3,r3,r13
ST r3,r0,@cv_j
LD r2,r0,@wm_zn
CMP r3,r2
JMP[GE] @cv_no
MOVI r4,#ZOL
MOVHI r4,#ZOH
ADD r4,r4,r3
LD r5,r4,0
SHL r5,r5,5
MOVI r6,#WTL
MOVHI r6,#WTH
ADD r5,r5,r6
LD r7,r0,@cv_a
LD r8,r7,#W_X
LD r9,r7,#W_W
ADD r9,r8,r9
LD r10,r5,#W_X
CMP r9,r10
JMP[LE] @cv_next
LD r11,r5,#W_W
ADD r11,r10,r11
MOVI r12,6
ADD r11,r11,r12
CMP r11,r8
JMP[LE] @cv_next
LD r8,r7,#W_Y
LD r9,r7,#W_H
ADD r9,r8,r9
LD r10,r5,#W_Y
CMP r9,r10
JMP[LE] @cv_next
LD r11,r5,#W_H
ADD r11,r10,r11
MOVI r12,6
ADD r11,r11,r12
CMP r11,r8
JMP[LE] @cv_next
cv_yes:
MOVI r1,1
RET
cv_no:
MOVI r1,0
RET
wm_tick_overlay:
.word 0
cv_id:
.word 0
cv_j:
.word 0
cv_a:
.word 0
; ---- wm_enlarge: r1=id r2=fit_w r3=fit_h (0 = fill the screen below the top bar). Toggles enlarged/restored. UNTESTED (r25 WIP) ----
wm_enlarge:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,@en_fw
ST r3,r0,@en_fh
CALL @wm_wbase
ST r1,r0,@en_b
LD r2,r1,#W_FLAGS
CMP r2,r0
JMP[NE] @en_restore
LD r2,r1,#W_X
ST r2,r1,#W_SX
LD r2,r1,#W_Y
ST r2,r1,#W_SY
LD r2,r1,#W_W
ST r2,r1,#W_SW
LD r2,r1,#W_H
ST r2,r1,#W_SH
MOVI r2,1
ST r2,r1,#W_FLAGS
LD r4,r0,@fb_w
LD r5,r0,@en_fw
CMP r5,r0
JMP[EQ] @en_w
CMP r5,r4
JMP[GE] @en_w
ADD r4,r5,r0
en_w:
ST r4,r1,#W_W
LD r5,r0,@fb_w
SUB r5,r5,r4
SHR r5,r5,1
ST r5,r1,#W_X
LD r4,r0,@fb_h
MOVI r6,#TOPH
SUB r4,r4,r6
MOVI r7,#TASKH
SUB r4,r4,r7
LD r5,r0,@en_fh
CMP r5,r0
JMP[EQ] @en_h
CMP r5,r4
JMP[GE] @en_h
ADD r4,r5,r0
en_h:
ST r4,r1,#W_H
LD r5,r0,@fb_h
SUB r5,r5,r6
MOVI r7,#TASKH
SUB r5,r5,r7
SUB r5,r5,r4
SHR r5,r5,1
ADD r5,r5,r6
ST r5,r1,#W_Y
JMP @en_done
en_restore:
LD r2,r1,#W_SX
ST r2,r1,#W_X
LD r2,r1,#W_SY
ST r2,r1,#W_Y
LD r2,r1,#W_SW
ST r2,r1,#W_W
LD r2,r1,#W_SH
ST r2,r1,#W_H
ST r0,r1,#W_FLAGS
en_done:
MOVI r1,1
ST r1,r0,@wm_redraw
SUB r14,r14,r13
LD r15,r14,0
RET
en_fw:
.word 0
en_fh:
.word 0
en_b:
.word 0
; ---- wm_draw_window: r1=id native modern frame, active accents, soft shadow. ----
wm_draw_window:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@dw_id
CALL @wm_top
LD r2,r0,@dw_id
MOVI r3,0
CMP r1,r2
JMP[NE] @dw_cx
MOVI r3,1
dw_cx:
ST r3,r0,@dw_foc
LD r1,r0,@dw_id
CALL @wm_wbase
ST r1,r0,@dw_b
; A repair clip that misses this window means no pixel of it changed.
LD r2,r0,@fb_clip_on
CMP r2,r0
JMP[EQ] @dw_clip_ok
LD r5,r1,#W_X
MOVI r6,6
SUB r5,r5,r6
LD r6,r1,#W_W
ADD r6,r5,r6
MOVI r7,12
ADD r6,r6,r7
LD r7,r0,@fb_clip_x0
CMP r6,r7
JMP[LE] @dw_ret
LD r7,r0,@fb_clip_x1
CMP r5,r7
JMP[GE] @dw_ret
LD r5,r1,#W_Y
MOVI r6,6
SUB r5,r5,r6
LD r6,r1,#W_H
ADD r6,r5,r6
MOVI r7,12
ADD r6,r6,r7
LD r7,r0,@fb_clip_y0
CMP r6,r7
JMP[LE] @dw_ret
LD r7,r0,@fb_clip_y1
CMP r5,r7
JMP[GE] @dw_ret
dw_clip_ok:
; Layered rounded depth; every pixel is guest-native.
; The existing rect routine clips at the screen edge.
LD r1,r0,@dw_b
LD r2,r1,#W_Y
MOVI r6,6
ADD r2,r2,r6
LD r3,r1,#W_W
LD r4,r1,#W_H
LD r1,r1,#W_X
ADD r1,r1,r6
MOVI r5,#C_SHADOW
CALL @wm_round
LD r1,r0,@dw_b
LD r2,r1,#W_Y
MOVI r6,3
ADD r2,r2,r6
LD r3,r1,#W_W
LD r4,r1,#W_H
LD r1,r1,#W_X
ADD r1,r1,r6
MOVI r5,#C_SHADOW_NEAR
CALL @wm_round
LD r1,r0,@dw_b
LD r2,r1,#W_Y
LD r3,r1,#W_W
LD r4,r1,#W_H
LD r1,r1,#W_X
LD r5,r0,@dw_foc
MOVI r6,#C_CHROME_EDGE
CMP r5,r0
JMP[EQ] @dw_bc
MOVI r6,#C_SILVER_HI
dw_bc:
ADD r5,r6,r0
CALL @wm_round
; Silver outline then a continuous window-background inset. The title
; begins at x+3,y+3: two native pixels of slate between silver and blue.
LD r9,r0,@dw_b
LD r1,r9,#W_X
ADD r1,r1,r13
LD r2,r9,#W_Y
ADD r2,r2,r13
LD r3,r9,#W_W
MOVI r6,2
SUB r3,r3,r6
LD r4,r9,#W_H
SUB r4,r4,r6
MOVI r5,#C_BODY
CALL @wm_round
; Rounded inset title cap. Focus is expressed through silver brightness,
; not a cyan or green rail. All app content uses the same slate surface.
LD r9,r0,@dw_b
LD r1,r9,#W_X
MOVI r6,3
ADD r1,r1,r6
LD r2,r9,#W_Y
ADD r2,r2,r6
LD r3,r9,#W_W
MOVI r6,6
SUB r3,r3,r6
MOVI r4,14
LD r5,r0,@dw_foc
MOVI r6,#C_CHROME_IDLE
CMP r5,r0
JMP[EQ] @dw_tc
MOVI r6,#C_CHROME
dw_tc:
ADD r5,r6,r0
CALL @wm_round
; Subtle bevel highlight follows the flat portion of the curved cap.
LD r9,r0,@dw_b
LD r1,r9,#W_X
MOVI r6,8
ADD r1,r1,r6
LD r2,r9,#W_Y
MOVI r6,3
ADD r2,r2,r6
LD r3,r9,#W_W
MOVI r6,16
SUB r3,r3,r6
MOVI r4,1
MOVI r5,#C_BEVEL_LIGHT
CALL @wm_rect
dw_noaccent:
; Display a stable slot number before the title. Two Terminal windows
; are now distinguishable, so closing one cannot look like it returned.
LD r9,r0,@dw_b
LD r1,r9,#W_X
MOVI r5,8
ADD r1,r1,r5
LD r2,r9,#W_Y
MOVI r5,4
ADD r2,r2,r5
LD r3,r0,@dw_id
MOVI r5,49
ADD r3,r3,r5
MOVI r4,#C_CHROME_EDGE
CALL @fb_char7
LD r9,r0,@dw_b
LD r1,r9,#W_X
MOVI r5,22
ADD r1,r1,r5
LD r2,r9,#W_Y
MOVI r5,4
ADD r2,r2,r5
LD r3,r9,#W_TITLE
LD r5,r9,#W_X
LD r6,r9,#W_W
ADD r5,r5,r6
MOVI r6,75
SUB r5,r5,r6
ST r5,r0,@t7_clip
MOVI r4,#C_TXT
CALL @fb_text7
ST r0,r0,@t7_clip
LD r9,r0,@dw_b
LD r1,r9,#W_X
LD r3,r9,#W_W
ADD r1,r1,r3
MOVI r5,#WM_CLOSE_X
SUB r1,r1,r5
LD r2,r9,#W_Y
MOVI r5,4
ADD r2,r2,r5
MOVI r3,18
MOVI r4,12
MOVI r5,#C_SILVER_LO
CALL @wm_round
LD r9,r0,@dw_b
LD r1,r9,#W_X
LD r3,r9,#W_W
ADD r1,r1,r3
MOVI r5,#WM_CLOSE_X
SUB r1,r1,r5
ADD r1,r1,r13
LD r2,r9,#W_Y
MOVI r5,5
ADD r2,r2,r5
MOVI r3,16
MOVI r4,10
MOVI r5,#C_CONTROL_CLOSE
CALL @wm_round
LD r9,r0,@dw_b
LD r1,r9,#W_X
LD r3,r9,#W_W
ADD r1,r1,r3
MOVI r5,19
SUB r1,r1,r5
LD r2,r9,#W_Y
MOVI r5,4
ADD r2,r2,r5
MOVI r3,120
MOVI r4,#C_TXT
CALL @fb_char7
LD r9,r0,@dw_b
LD r1,r9,#W_X
LD r3,r9,#W_W
ADD r1,r1,r3
MOVI r5,#WM_MAX_X
SUB r1,r1,r5
LD r2,r9,#W_Y
MOVI r5,4
ADD r2,r2,r5
MOVI r3,18
MOVI r4,12
MOVI r5,#C_SILVER_LO
CALL @wm_round
LD r9,r0,@dw_b
LD r1,r9,#W_X
LD r3,r9,#W_W
ADD r1,r1,r3
MOVI r5,#WM_MAX_X
SUB r1,r1,r5
ADD r1,r1,r13
LD r2,r9,#W_Y
MOVI r5,5
ADD r2,r2,r5
MOVI r3,16
MOVI r4,10
MOVI r5,#C_CONTROL
CALL @wm_round
LD r9,r0,@dw_b
LD r1,r9,#W_X
LD r3,r9,#W_W
ADD r1,r1,r3
MOVI r5,43
SUB r1,r1,r5
LD r2,r9,#W_Y
MOVI r5,4
ADD r2,r2,r5
MOVI r3,43
MOVI r4,#C_TXT
CALL @fb_char7
; Minimize control at x+w-46, matching raw PS/2 hit testing. The
; existing maximize (x+w-31) and close (x+w-16) are unchanged.
LD r9,r0,@dw_b
LD r1,r9,#W_X
LD r3,r9,#W_W
ADD r1,r1,r3
MOVI r5,#WM_MIN_X
SUB r1,r1,r5
LD r2,r9,#W_Y
MOVI r5,4
ADD r2,r2,r5
MOVI r3,18
MOVI r4,12
MOVI r5,#C_SILVER_LO
CALL @wm_round
LD r9,r0,@dw_b
LD r1,r9,#W_X
LD r3,r9,#W_W
ADD r1,r1,r3
MOVI r5,#WM_MIN_X
SUB r1,r1,r5
ADD r1,r1,r13
LD r2,r9,#W_Y
MOVI r5,5
ADD r2,r2,r5
MOVI r3,16
MOVI r4,10
MOVI r5,#C_CONTROL
CALL @wm_round
LD r9,r0,@dw_b
LD r1,r9,#W_X
LD r3,r9,#W_W
ADD r1,r1,r3
MOVI r5,67
SUB r1,r1,r5
LD r2,r9,#W_Y
MOVI r5,4
ADD r2,r2,r5
MOVI r3,45
MOVI r4,#C_TXT
CALL @fb_char7
LD r1,r0,@dw_id
MOVI r2,1
CALL @wm_kcall
; Corner resize grip: Shift+F2 then arrow keys changes geometry. Drawn
; after app contents, in the frame, so the affordance remains visible.
LD r9,r0,@dw_b
LD r1,r9,#W_X
LD r3,r9,#W_W
ADD r1,r1,r3
MOVI r5,12
SUB r1,r1,r5
LD r2,r9,#W_Y
LD r4,r9,#W_H
ADD r2,r2,r4
MOVI r5,7
SUB r2,r2,r5
MOVI r3,8
MOVI r4,2
MOVI r5,#C_CHROME_EDGE
CALL @wm_rect
dw_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
dw_id:
.word 0
dw_foc:
.word 0
dw_b:
.word 0
s_nan0s:
.str "NaN/0S"
s_dock:
.str "NaN/0S  |  APPS"
s_dock_window:
.str "WINDOW"
s_notice:
.str "NaN/0S  |  NATIVE WINDOW MANAGER"
; Browser VBE desktop: build a complete scene in the second framebuffer-sized
; VRAM region. The native x64 core maps 2 MiB: constrain both pages to <=2 MiB.
; All normal incremental writes still target the visible page. The lattice
; ring starts after both pages when batching is enabled.
wm_batch_enabled:
.word 0
wm_defer_paint:
.word 0
wm_full_paints:
.word 0
wm_one_paints:
.word 0
wm_scene_begin:
LD r1,r0,@fb_clip_on
CMP r1,r0
RET[NE]
LD r1,r0,@wm_batch_enabled
CMP r1,r0
RET[EQ]
LD r1,r0,@fb_w
MOVI r2,640
CMP r1,r2
RET[LT]
LD r2,r0,@fb_h
MUL r1,r1,r2
LA r2,0x100000
CMP r1,r2
RET[GT]
ST r1,r0,@fb_scene_offset
ST r13,r0,@fb_mark_suppress
RET
wm_scene_end:
LD r1,r0,@fb_scene_offset
CMP r1,r0
RET[EQ]
; FBCOPY count,destination,source. Publish once, after composition.
FBCOPY r1,r0,r1
ST r0,r0,@fb_scene_offset
ST r0,r0,@fb_mark_suppress
RET
; ---- wm_repair: r1=x r2=y r3=w r4=h -> repaint only that rectangle ----
; Rebuild the desktop, windows and dock inside the rectangle. The clip keeps
; every native primitive to the damaged pixels, so closing or uncovering a
; small window no longer repaints the whole screen.
wm_repair:
ST r15,r14,0
ADD r14,r14,r13
CMP r1,r0
ADD[LT] r1,r0,r0
CMP r2,r0
ADD[LT] r2,r0,r0
LD r5,r0,@fb_w
ADD r6,r1,r3
CMP r6,r5
ADD[GT] r6,r5,r0
LD r5,r0,@fb_h
ADD r7,r2,r4
CMP r7,r5
ADD[GT] r7,r5,r0
CMP r6,r1
JMP[LE] @wrp_done
CMP r7,r2
JMP[LE] @wrp_done
ST r1,r0,@fb_clip_x0
ST r2,r0,@fb_clip_y0
ST r6,r0,@fb_clip_x1
ST r7,r0,@fb_clip_y1
MOVI r5,1
ST r5,r0,@fb_clip_on
CALL @wm_draw_all
ST r0,r0,@fb_clip_on
CALL @wm_draw_taskbar
wrp_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- wm_draw_all: desktop, windows and native taskbar ----
wm_draw_all:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@wm_full_paints
ADD r1,r1,r13
ST r1,r0,@wm_full_paints
CALL @wm_scene_begin
LD r1,r0,@wm_theme_desk
CALL @fb_clear
MOVI r1,0
MOVI r2,0
LD r3,r0,@fb_w
MOVI r4,#TOPH
MOVI r5,#C_BAR
CALL @wm_rect
MOVI r1,6
MOVI r2,2
MOVI r3,@s_nan0s
MOVI r4,#C_YEL
CALL @fb_text7
LD r5,r0,@fb_w
MOVI r6,900
MOVI r3,@s_hint
CMP r5,r6
JMP[GE] @da_hl
MOVI r3,@s_hint2
da_hl:
MOVI r1,64
MOVI r2,2
LD r5,r0,@fb_w
MOVI r6,148
SUB r5,r5,r6
ST r5,r0,@t7_clip
MOVI r4,#C_TXT
CALL @fb_text7
ST r0,r0,@t7_clip
ST r0,r0,@da_i
da_loop:
LD r1,r0,@da_i
LD r2,r0,@wm_zn
CMP r1,r2
JMP[GE] @da_done
MOVI r3,#ZOL
MOVHI r3,#ZOH
ADD r3,r3,r1
LD r1,r3,0
CALL @wm_draw_window
LD r1,r0,@da_i
ADD r1,r1,r13
ST r1,r0,@da_i
JMP @da_loop
da_done:
CALL @wm_draw_taskbar
CALL @wm_scene_end
SUB r14,r14,r13
LD r15,r14,0
RET

; Taskbar is drawn in the guest framebuffer after all windows. Each
; visible or minimized app occupies its stable slot (8 windows max).
; The focused slot receives the vivid accent; hidden windows are dimmed.
wm_draw_taskbar:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,@fb_h
MOVI r3,#TASKH
SUB r2,r2,r3
ST r2,r0,@wd_y
MOVI r1,0
LD r3,r0,@fb_w
MOVI r4,#TASKH
MOVI r5,#C_DOCK_EDGE
CALL @wm_round
MOVI r1,1
LD r2,r0,@wd_y
ADD r2,r2,r13
LD r3,r0,@fb_w
MOVI r6,2
SUB r3,r3,r6
MOVI r4,#TASKH
SUB r4,r4,r6
MOVI r5,#C_DOCK
CALL @wm_round
MOVI r1,4
LD r2,r0,@wd_y
MOVI r3,9
ADD r2,r2,r3
MOVI r3,@s_dock
MOVI r4,#C_YEL
CALL @fb_text7
MOVI r1,0
ST r1,r0,@wd_i
wd_loop:
LD r1,r0,@wd_i
MOVI r2,#MAXW
CMP r1,r2
JMP[GE] @wd_done
CALL @wm_wbase
LD r2,r1,#W_ALIVE
CMP r2,r0
JMP[EQ] @wd_next
ST r1,r0,@wd_b
; Shared taskbar geometry: 100px buttons, 10px gaps, stable slot IDs.
LD r6,r0,@wd_i
MOVI r7,#TASK_PITCH
MUL r6,r6,r7
MOVI r7,#TASK_X
ADD r6,r6,r7
ST r6,r0,@wd_x
LD r1,r0,@fb_w
MOVI r2,#TASK_WIDTH
ADD r2,r2,r6
CMP r2,r1
JMP[GT] @wd_done
LD r1,r0,@wd_b
LD r2,r1,#W_FLAGS
MOVI r3,2
BOOL.8 r2,r2,r3
MOVI r5,#C_INACTIVE
CMP r2,r0
JMP[NE] @wd_frame
LD r1,r0,@wd_i
CALL @wm_top
LD r2,r0,@wd_i
CMP r1,r2
JMP[NE] @wd_frame
MOVI r5,#C_FOC
wd_frame:
LD r1,r0,@wd_x
LD r2,r0,@wd_y
MOVI r3,4
ADD r2,r2,r3
MOVI r3,#TASK_WIDTH
MOVI r4,21
CALL @wm_round
LD r1,r0,@wd_x
ADD r1,r1,r13
LD r2,r0,@wd_y
MOVI r3,5
ADD r2,r2,r3
MOVI r3,#TASK_WIDTH
MOVI r6,2
SUB r3,r3,r6
MOVI r4,19
MOVI r5,#C_CHROME_IDLE
CALL @wm_round
; Center ID + space + title as one measured label (7px ink, 8px pitch).
; Limit to ten title glyphs so even long names fit the 100px button.
LD r1,r0,@wd_b
LD r10,r1,#W_TITLE
MOVI r11,0
MOVI r12,0
MOVI r8,0
wd_measure:
MOVI r7,#TASK_LABEL_MAX
CMP r8,r7
JMP[GE] @wd_measured
CALL @fb_nextbyte
CMP r6,r0
JMP[EQ] @wd_measured
MOVI r7,10
CMP r6,r7
JMP[EQ] @wd_measured
ADD r8,r8,r13
JMP @wd_measure
wd_measured:
ST r8,r0,@wd_len
MOVI r7,2
ADD r8,r8,r7
SHL r8,r8,3
SUB r8,r8,r13
MOVI r7,#TASK_WIDTH
SUB r7,r7,r8
SHR r7,r7,1
LD r1,r0,@wd_x
ADD r1,r1,r7
ST r1,r0,@wd_label_x
LD r2,r0,@wd_y
MOVI r4,9
ADD r2,r2,r4
LD r3,r0,@wd_i
MOVI r4,49
ADD r3,r3,r4
MOVI r4,#C_CHROME_EDGE
CALL @fb_char7
LD r1,r0,@wd_b
LD r3,r1,#W_TITLE
LD r1,r0,@wd_label_x
MOVI r4,16
ADD r1,r1,r4
LD r2,r0,@wd_y
MOVI r4,9
ADD r2,r2,r4
LD r5,r0,@wd_len
SHL r5,r5,3
ADD r5,r1,r5
ST r5,r0,@t7_clip
MOVI r4,#C_TXT
CALL @fb_text7
ST r0,r0,@t7_clip
wd_next:
LD r1,r0,@wd_i
ADD r1,r1,r13
ST r1,r0,@wd_i
JMP @wd_loop
wd_done:
LD r1,r0,@wm_notice_ticks
CMP r1,r0
JMP[EQ] @wd_ret
; Compact toast above taskbar. Notification text uses a fixed in-guest
; string, so no host-side DOM or notifications are needed.
MOVI r1,18
LD r2,r0,@wd_y
MOVI r3,33
SUB r2,r2,r3
MOVI r3,330
MOVI r4,28
MOVI r5,#C_CHROME_EDGE
CALL @wm_round
MOVI r1,19
LD r2,r0,@wd_y
MOVI r3,32
SUB r2,r2,r3
MOVI r3,328
MOVI r4,26
MOVI r5,#C_CHROME
CALL @wm_round
MOVI r1,24
LD r2,r0,@wd_y
MOVI r3,29
SUB r2,r2,r3
MOVI r3,@s_notice
MOVI r4,#C_TXT
CALL @fb_text7
wd_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
wd_i:
.word 0
wd_x:
.word 0
wd_len:
.word 0
wd_label_x:
.word 0
wd_y:
.word 0
wd_b:
.word 0
wm_notice_ticks:
.word 0
wm_theme:
.word 0
wm_theme_desk:
.word 18
wm_theme_accent:
.word 11
wm_theme_title:
.word 1
; Shift+F5 guest-native theme cycling: Midnight, Ember, Ocean.
wm_theme_toggle:
LD r1,r0,@wm_theme
ADD r1,r1,r13
MOVI r2,3
CMP r1,r2
JMP[LT] @wm_theme_apply
MOVI r1,0
wm_theme_apply:
ST r1,r0,@wm_theme
MOVI r2,18
MOVI r3,11
MOVI r4,1
CMP r1,r0
JMP[EQ] @wm_theme_store
MOVI r5,1
CMP r1,r5
JMP[NE] @wm_theme_ocean
MOVI r2,20
MOVI r3,13
MOVI r4,5
JMP @wm_theme_store
wm_theme_ocean:
MOVI r2,1
MOVI r3,14
MOVI r4,3
wm_theme_store:
ST r2,r0,@wm_theme_desk
ST r3,r0,@wm_theme_accent
ST r4,r0,@wm_theme_title
MOVI r1,1
ST r1,r0,@wm_redraw
RET

; wm_notice: r1=duration in tick periods, zero means 15 cycles.
wm_notice:
CMP r1,r0
JMP[NE] @wn_store
MOVI r1,15
wn_store:
ST r1,r0,@wm_notice_ticks
MOVI r2,1
ST r2,r0,@wm_redraw
RET

; wm_minimize: r1=window id. Preserve app state and buffers while removing
; the window from z-order; an empty desktop remains usable.
wm_minimize:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@wm_min_id
MOVI r2,#MAXW
CMP r1,r2
JMP[GE] @wm_min_done
CALL @wm_wbase
ST r1,r0,@wm_min_b
LD r2,r1,#W_ALIVE
CMP r2,r0
JMP[EQ] @wm_min_done
LD r2,r1,#W_X
MOVI r3,8
SUB r2,r2,r3
ST r2,r0,@wmi_x
LD r2,r1,#W_Y
MOVI r3,8
SUB r2,r2,r3
ST r2,r0,@wmi_y
LD r3,r1,#W_W
MOVI r4,16
ADD r3,r3,r4
ST r3,r0,@wmi_w
LD r4,r1,#W_H
MOVI r5,16
ADD r4,r4,r5
ST r4,r0,@wmi_h
LD r2,r1,#W_FLAGS
MOVI r3,2
BOOL.14 r2,r2,r3
ST r2,r1,#W_FLAGS
LD r1,r0,@wm_min_id
CALL @wm_zremove
LD r1,r0,@wmi_x
LD r2,r0,@wmi_y
LD r3,r0,@wmi_w
LD r4,r0,@wmi_h
CALL @wm_repair
wm_min_done:
SUB r14,r14,r13
LD r15,r14,0
RET
wm_min_id:
.word 0
wm_min_b:
.word 0
wmi_x:
.word 0
wmi_y:
.word 0
wmi_w:
.word 0
wmi_h:
.word 0

wm_taskbar_select:
; r1 is the visible taskbar index.  Map it to the stable window slot by
; counting live slots in the same order wm_draw_taskbar uses.
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@wts_idx
ST r0,r0,@wts_slot
ST r0,r0,@wts_n
wts_scan:
LD r1,r0,@wts_slot
MOVI r2,#MAXW
CMP r1,r2
JMP[GE] @wts_done
CALL @wm_wbase
LD r2,r1,#W_ALIVE
CMP r2,r0
JMP[EQ] @wts_next
LD r2,r0,@wts_n
LD r3,r0,@wts_idx
CMP r2,r3
JMP[EQ] @wts_found
ADD r2,r2,r13
ST r2,r0,@wts_n
wts_next:
LD r1,r0,@wts_slot
ADD r1,r1,r13
ST r1,r0,@wts_slot
JMP @wts_scan
wts_found:
LD r1,r0,@wts_slot
ST r1,r0,@wts_id
LD r1,r0,@wts_id
CALL @wm_top
LD r2,r0,@wts_id
CMP r1,r2
JMP[NE] @wts_raise
ADD r1,r2,r0
CALL @wm_minimize
JMP @wts_done
wts_raise:
LD r1,r0,@wts_id
CALL @wm_activate_slot
wts_done:
SUB r14,r14,r13
LD r15,r14,0
RET
wts_id:
.word 0
wts_idx:
.word 0
wts_slot:
.word 0
wts_n:
.word 0

; wm_activate_slot: r1=0..7 stable taskbar slot, restore if minimized,
; then raise and focus. Use Ctrl+1..8 so window switching never relies on mouse.
wm_activate_slot:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@was_id
MOVI r2,#MAXW
CMP r1,r2
JMP[GE] @was_done
CALL @wm_wbase
LD r2,r1,#W_ALIVE
CMP r2,r0
JMP[EQ] @was_done
LD r2,r1,#W_FLAGS
MOVI r3,0xFFFD
BOOL.8 r2,r2,r3
ST r2,r1,#W_FLAGS
LD r1,r0,@was_id
CALL @wm_raise
was_done:
SUB r14,r14,r13
LD r15,r14,0
RET
was_id:
.word 0

; wm_restore_minimized: restore the most recently indexed live minimized slot.
wm_restore_minimized:
ST r15,r14,0
ADD r14,r14,r13
MOVI r8,0
wm_rm_loop:
CMP r8,r0
JMP[LT] @wm_rm_done
MOVI r1,#MAXW
CMP r8,r1
JMP[GE] @wm_rm_done
ADD r1,r8,r0
CALL @wm_wbase
LD r2,r1,#W_ALIVE
CMP r2,r0
JMP[EQ] @wm_rm_next
LD r2,r1,#W_FLAGS
MOVI r3,2
BOOL.8 r4,r2,r3
CMP r4,r0
JMP[EQ] @wm_rm_next
MOVI r3,0xFFFD
BOOL.8 r2,r2,r3
ST r2,r1,#W_FLAGS
ADD r1,r8,r0
CALL @wm_raise
JMP @wm_rm_done
wm_rm_next:
ADD r8,r8,r13
JMP @wm_rm_loop
wm_rm_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; wm_snap: r1=id r2=0 left / 1 right; full 50% tiling.
; Uses the same guest-managed geometry as wm_enlarge; does not alter app data.
wm_snap:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@ws_id
ST r2,r0,@ws_side
CALL @wm_wbase
LD r4,r1,#W_FLAGS
MOVI r5,1
BOOL.8 r6,r4,r5
CMP r6,r0
JMP[EQ] @ws_normal
LD r5,r1,#W_SX
ST r5,r1,#W_X
LD r5,r1,#W_SY
ST r5,r1,#W_Y
LD r5,r1,#W_SW
ST r5,r1,#W_W
LD r5,r1,#W_SH
ST r5,r1,#W_H
ST r0,r1,#W_FLAGS
ws_normal:
LD r4,r0,@fb_w
SHR r4,r4,1
MOVI r5,6
SUB r4,r4,r5
ST r4,r1,#W_W
LD r5,r0,@ws_side
CMP r5,r0
JMP[EQ] @ws_left
LD r5,r0,@fb_w
SHR r5,r5,1
MOVI r6,3
ADD r5,r5,r6
JMP @ws_x
ws_left:
MOVI r5,3
ws_x:
ST r5,r1,#W_X
MOVI r5,#TOPH
MOVI r6,4
ADD r5,r5,r6
ST r5,r1,#W_Y
LD r5,r0,@fb_h
MOVI r6,#TASKH
SUB r5,r5,r6
MOVI r6,#TOPH
SUB r5,r5,r6
MOVI r6,8
SUB r5,r5,r6
ST r5,r1,#W_H
MOVI r1,1
ST r1,r0,@wm_redraw
SUB r14,r14,r13
LD r15,r14,0
RET
ws_id:
.word 0
ws_side:
.word 0

; wm_tile: arrange all non-minimized, visible windows in a 2-column grid.
wm_tile:
ST r15,r14,0
ADD r14,r14,r13
; One window gets the whole work area. Otherwise distribute into 2 columns
; and ceil(n/2) rows, not a fixed 2x4 grid that wastes most of the screen.
LD r1,r0,@wm_zn
MOVI r2,1
CMP r1,r2
JMP[NE] @wt_two_cols
MOVI r2,1
JMP @wt_cols_set
wt_two_cols:
MOVI r2,2
wt_cols_set:
ST r2,r0,@wt_cols
LD r3,r0,@fb_w
DIV r3,r3,r2
ST r3,r0,@wt_w
LD r1,r0,@wm_zn
ADD r1,r1,r2
SUB r1,r1,r13
DIV r1,r1,r2
MOVI r3,1
CMP r1,r3
JMP[GE] @wt_rows
MOVI r1,1
wt_rows:
LD r3,r0,@fb_h
MOVI r4,54
SUB r3,r3,r4
DIV r3,r3,r1
ST r3,r0,@wt_h
ST r0,r0,@wt_i
wt_loop:
LD r2,r0,@wt_i
LD r3,r0,@wm_zn
CMP r2,r3
JMP[GE] @wt_done
MOVI r4,#ZOL
MOVHI r4,#ZOH
ADD r4,r4,r2
LD r1,r4,0
CALL @wm_wbase
; Compute cell x from index modulo columns, row from index / columns.
LD r2,r0,@wt_i
LD r3,r0,@wt_cols
DIV r4,r2,r3
MUL r4,r4,r3
SUB r4,r2,r4
LD r5,r0,@wt_w
MUL r4,r4,r5
MOVI r6,4
ADD r4,r4,r6
ST r4,r1,#W_X
LD r2,r0,@wt_i
LD r3,r0,@wt_cols
DIV r2,r2,r3
LD r5,r0,@wt_h
MUL r2,r2,r5
MOVI r6,#TOPH
ADD r2,r2,r6
MOVI r6,4
ADD r2,r2,r6
ST r2,r1,#W_Y
LD r5,r0,@wt_w
MOVI r6,8
SUB r5,r5,r6
ST r5,r1,#W_W
LD r5,r0,@wt_h
MOVI r6,4
SUB r5,r5,r6
ST r5,r1,#W_H
ST r0,r1,#W_FLAGS
LD r2,r0,@wt_i
ADD r2,r2,r13
ST r2,r0,@wt_i
JMP @wt_loop
wt_done:
MOVI r1,1
ST r1,r0,@wm_redraw
SUB r14,r14,r13
LD r15,r14,0
RET
wt_cols:
.word 0
wt_w:
.word 0
wt_h:
.word 0
wt_i:
.word 0

; Periodic self-expiring toast; only invalidate when its lifetime ends.
wm_notice_tick:
LD r1,r0,@wm_notice_ticks
CMP r1,r0
RET[EQ]
SUB r1,r1,r13
ST r1,r0,@wm_notice_ticks
CMP r1,r0
RET[NE]
MOVI r1,1
ST r1,r0,@wm_redraw
RET

da_i:
.word 0
s_hint:
.str "F1 APPS F2 MOVE SHIFT+F2 SIZE F3 MAX F4 DIALOG F5 SET F8 MIN F9 TILE F10/11 SNAP F12 REST"
s_hint2:
.str "F1 APPS F2 MOVE F3 MAX F8 MIN F9 TILE"
wm_zn:
.word 0
wm_redraw:
.word 0

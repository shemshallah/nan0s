; NaN/0S GUI CARTRIDGE: desktop + overlapping windows, all NaN16.
; The Terminal runs the NANIX native POSIX command layer.
; Programs: Terminal (virtual console), Sierpinski (stateless rule-90 pixel window),
; Monitor (double-endian timer lamps), Hex (live guest memory viewer).
; Keys (kbd.nas, 1024x768): TAB focus | F2 MOVE mode (arrows move, ENTER leaves) | F3 enlarge/restore | ESC close.
; Terminal commands (first letter): h c v w l m x t s(settings) n(nannet) u(utils) f(files) e(run C demo) q.
; e compiles and runs a C program with the raw-NaN16 ncc front end (src/lib/ncc.nas, linked in the shell region and called with far CALLs) inside this terminal.
; F5 Settings, F6 NaNNet, F7 System utilities (single-instance).
; Window manager: src/lib/wm.nas. Framebuffer: fb.nas. Text: NaNGlyph 8x13 cells (fbtext.nas+font7.nas). Keys: kbd.nas. No native GUI code.
.equ SLOT 8192
.equ PERIOD 100
; x64 TICK uses the instruction counter (PIT IRQ absent in long-mode v86).
; Refresh housekeeping at a human-visible rate, not every 100 instructions.
.equ PERIOD64 2000000
.equ VCW 128
.equ CEB 8800000
.equ CE_BUF 2200000
.equ DBG_KIND 8
.equ DBG_RESET 5800
.equ DBG_STEP 5801
.equ DBG_RUN 5802
.equ DBG_BEGIN 5803
.equ DBG_REG 5804
.equ DBG_PC 5805
.equ DBG_STATUS 5806
.equ DBG_HIST 5807
.equ DBG_STACK 5808
.equ DBG_COUNTS 5809
.equ DBG_BREAK 5810
.equ DBG_WATCH 5811
.equ DBG_REC 5812
.equ DBG_CART 5813
.equ DBG_MEM 5950
.equ DBG_MEM_CLS 5952
.equ DBG_LOG 5951
.equ DBG_REG_SET 5953
.equ DBG_MEM_SET 5954
.equ DBG_BP_LIST 5955
.equ DBG_BP_TOGGLE 5956
.equ DBG_WP_LIST 5957
.equ DBG_WP_TOGGLE 5958
.equ DBG_PC_SET 5959
.equ DBG_TBUF 5960
.equ DBG_MEM_GETH 5961
.equ DBG_MEM_SETH 5962
.equ DBG_USNAP 5963
.equ DBG_UINVAL 5964
.equ DBG_UDONE 5965
.equ DBG_STATE_SET 5966
.equ DBG_STATE_GET 5967
.equ DBG_UPOP 5968
.equ DBG_MEM_GETH_CLS 5969
.equ DBG_CKPT_TO 5970
.equ DBG_CKPT_FROM 5971
.equ DBG_MAP 5972
.equ TOC_SNAP 0x70000
.org 8192
JMP @cart_entry
.include "../lib/fb.nas"
.include "../lib/fbtext.nas"
.include "../lib/font7.nas"
.include "../lib/kbd.nas"
.equ GUI_W 1024
.equ GUI_H 768
.equ GUI_RAMFS 0
; Browser builds set this to 1: the page's Terminal overlay renders the text
; buffer, so the guest must only update the buffer (no per-cell glyph paint
; and no full-window term_draw behind the overlay).
.equ GUI_TERM_OVERLAY 0
.include "../lib/wm.nas"
.include "../tools/disasm.nas"
cart_entry:
ST r15,r0,@g_ret
MOVI r13,1
MOVI r14,#STKL
MOVHI r14,#STKH
MOVI r1,#GUI_H
MOVI r2,#GUI_W
SHL r2,r2,16
ADD r1,r1,r2
CALL @fb_init_mode
MOVI r1,118
PUTC r1
MOVI r1,10
PUTC r1
CALL @kbd_init
MOVI r1,107
PUTC r1
MOVI r1,10
PUTC r1
CALL @wm_init
CALL @g64_init
MOVI r1,119
PUTC r1
MOVI r1,10
PUTC r1
; Browser RAMFS boot needs only the completed desktop. Native persistent
; boot retains the early empty desktop while ATA loads.
MOVI r1,#GUI_RAMFS
; Native VGA is the authoritative surface. Do not copy from offscreen
; VRAM: the v86 read path failed the actual desktop color gate.
ST r0,r0,@wm_batch_enabled
CMP r1,r0
JMP[NE] @g_skip_empty_desktop
CALL @wm_draw_all
g_skip_empty_desktop:
MOVI r1,100
PUTC r1
MOVI r1,10
PUTC r1
; Boot the live store if a valid NPAF snapshot is on the ATA disk.  The
; first boot (or a blank/corrupt disk) formats RAM and seeds the committed
; nanfs/ root; later boots keep runtime files and edits.
MOVI r5,#GUI_RAMFS
CMP r5,r0
JMP[NE] @g_nfs_fresh
CALL @nfs_load
CMP r1,r0
JMP[EQ] @g_nfs_fresh
; Snapshot hit: nfs_load has already validated the header and read every
; image sector.  S=first boot (format+seed+save), P=snapshot reboot.
MOVI r1,80
PUTC r1
JMP @g_nfs_ready
g_nfs_fresh:
MOVI r1,102
PUTC r1
MOVI r1,10
PUTC r1
MOVI r1,1
ST r1,r0,@nfs_quiet
CALL @nfs_format
MOVI r1,114
PUTC r1
MOVI r1,10
PUTC r1
CALL @rootfs_seed_all
MOVI r5,#GUI_RAMFS
CMP r5,r0
JMP[NE] @g_nfs_ram
MOVI r1,0
ST r1,r0,@nfs_quiet
CALL @nfs_save
g_nfs_ram:
MOVI r1,83
PUTC r1
g_nfs_ready:
ST r0,r0,@g_quit
ST r0,r0,@g_move
ST r0,r0,@g_cnt
; boot to the desktop with ONE terminal window (A2). Everything else (lattice,
; hex, monitor, settings, net, utilities) is launched from the terminal via
; `run <n>` / the named commands, which call gui_single/gui_open_new themselves.
ST r13,r0,@wm_defer_paint
MOVI r1,0
CALL @gui_open_new
ST r0,r0,@wm_defer_paint
ST r0,r0,@wm_redraw
CALL @wm_draw_all
CALL @g_bar
CALL @g64_mode
MOVI r1,10
PUTC r1
MOVI r1,71
PUTC r1
MOVI r1,85
PUTC r1
MOVI r1,73
PUTC r1
MOVI r1,32
PUTC r1
MOVI r1,82
PUTC r1
MOVI r1,69
PUTC r1
MOVI r1,65
PUTC r1
MOVI r1,68
PUTC r1
MOVI r1,89
PUTC r1
MOVI r1,10
PUTC r1
TICK r1
ST r1,r0,@g_last
g_loop:
LD r1,r0,@wm_redraw
CMP r1,r0
JMP[EQ] @g_nodraw
ST r0,r0,@wm_redraw
LA r12,0xE8000
ST r13,r12,8
CALL @wm_draw_all
CALL @g_bar
g_nodraw:
CALL @g64_mode
LD r1,r0,@g_quit
CMP r1,r0
JMP[NE] @g_exit
; Empty desktop remains live; browser or keyboard can open a new terminal.
CALL @kbd_poll
CALL @kbd_get
MOVI r4,0xFFFF
BOOL.8 r1,r1,r4
CMP r1,r0
JMP[EQ] @g_tick
ST r1,r0,@g_key
LA r12,0xE8000
ST r13,r12,8
CALL @g_onkey
JMP @g_loop
g_tick:
TICK r1
LD r2,r0,@g_last
SUB r3,r1,r2
MOVI r4,#PERIOD
LD r5,r0,@kb_ps2_poll
CMP r5,r0
JMP[EQ] @g_tick_period_ready
LA r4,#PERIOD64
g_tick_period_ready:
CMP r3,r4
JMP[LT] @g_loop
ST r1,r0,@g_last
LA r12,0xE8000
ST r13,r12,8
CALL @g_ticks
CALL @g_bar
JMP @g_loop
g_exit:
MOVI r1,0xFFFF
SHL r1,r1,16
DISPSET r1
CALL @fb_exit
LD r15,r0,@g_ret
RET
g_ret:
.word 0
g_quit:
.word 0
g_move:
.word 0
g_cnt:
.word 0
g_last:
.word 0
g_key:
.word 0
; Kernel shell process handshake.  Zero selects the single-process inline
; command path; a scheduler boot stores PID 2 here and the Terminal hands
; completed command lines to that process through req/done.
g_shell_pid:
.word 0
g_shell_req:
.word 0
g_shell_done:
.word 0
; Serialize Terminal cell/cursor updates between PID 1 (echo/input) and
; PID 2 (command output).  A process that finds it busy yields and retries.
g_vc_lock:
.word 0
; A multi-byte terminal write owns g_vc_lock and keeps it for the burst;
; vc_putc then skips the per-character acquire/release cycle.
g_vc_hold:
.word 0
g_vc_live:
.word 0
g_line_lock:
.word 0
; Phase-2 tty input: while PID 2 runs a command, completed Terminal lines
; are queued here instead of being treated as new shell commands.
g_shell_busy:
.word 0
g_stdin_ready:
.word 0
g_stdin_len:
.word 0
g_stdin_pos:
.word 0
g_stdin_eof:
.word 0
g_stdin_want:
.word 0
g_in_start:
.word 0
g_in_active:
.word 0
; Actual guest word count reported by the kernel boot (0 in the legacy
; single-cart image).  Programs and the shell use this instead of a constant.
g_mem_words:
.word 0
g_heap_free:
.word 0
; ---- top bar: MOVE flag and tick counter ----
g_bar:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@fb_w
MOVI r2,144
SUB r1,r1,r2
ST r1,r0,@gb_x
MOVI r2,1
MOVI r3,40
MOVI r4,15
MOVI r5,#C_BAR
CALL @wm_rect
LD r1,r0,@g_move
CMP r1,r0
JMP[EQ] @gb_clock
LD r1,r0,@gb_x
MOVI r2,2
MOVI r3,@s_move
MOVI r4,#C_YEL
CALL @fb_text7
gb_clock:
LD r1,r0,@gb_x
MOVI r2,46
ADD r1,r1,r2
MOVI r2,1
MOVI r3,96
MOVI r4,15
MOVI r5,#C_BAR
CALL @wm_rect
TICK r3
LD r1,r0,@gb_x
MOVI r2,70
ADD r1,r1,r2
MOVI r2,2
MOVI r4,8
MOVI r5,#C_TXT
CALL @wm_puthex
SUB r14,r14,r13
LD r15,r14,0
RET
gb_x:
.word 0
s_move:
.str "MOVE"
; ---- tick every live window ----
g_ticks:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,@gt_i
gt_loop:
LD r1,r0,@gt_i
MOVI r2,#MAXW
CMP r1,r2
JMP[GE] @gt_done
CALL @wm_wbase
LD r2,r1,#W_ALIVE
CMP r2,r0
JMP[EQ] @gt_next
LD r1,r0,@gt_i
MOVI r2,3
CALL @wm_kcall
gt_next:
LD r1,r0,@gt_i
ADD r1,r1,r13
ST r1,r0,@gt_i
JMP @gt_loop
gt_done:
SUB r14,r14,r13
LD r15,r14,0
RET
gt_i:
.word 0
; ---- open a window of kind r1 at (r2,r3) using the kind defaults ----
gui_open_at:
ST r15,r14,0
ADD r14,r14,r13
SHL r4,r1,2
MOVI r5,@kdef
ADD r4,r4,r5
LD r5,r4,0
LD r6,r4,1
LD r7,r4,2
ADD r4,r5,r0
ADD r5,r6,r0
ADD r6,r7,r0
CALL @wm_open
SUB r14,r14,r13
LD r15,r14,0
RET
; ---- open kind r1 at a staggered position ----
gui_open_new:
ST r15,r14,0
ADD r14,r14,r13
LD r4,r0,@g_cnt
ADD r5,r4,r13
ST r5,r0,@g_cnt
MOVI r5,7
BOOL.8 r4,r4,r5
MOVI r5,28
MUL r2,r4,r5
MOVI r5,60
ADD r2,r2,r5
MOVI r5,22
MUL r3,r4,r5
MOVI r5,40
ADD r3,r3,r5
CALL @gui_open_at
SUB r14,r14,r13
LD r15,r14,0
RET
; kdef: w, h, title per kind
kdef:
.word 560,344,@t_term,0
.word 380,300,@t_lat,0
.word 250,96,@t_mon,0
.word 520,300,@t_hex,0
.word 520,300,@t_set,0
.word 520,260,@t_net,0
.word 560,300,@t_util,0
.word 560,340,@t_br,0
.word 700,380,@t_dbg,0
.word 320,180,@t_apps,0
t_term:
.str "TERMINAL"
t_lat:
.str "SIERPINSKI"
t_mon:
.str "MONITOR"
t_hex:
.str "HEX"
kt:
.word @term_init,@term_draw,@term_key,@nop_k
.word @nop_k,@lat_draw,@nop_k,@lat_tick
.word @nop_k,@mon_draw,@nop_k,@mon_tick
.word @hex_init,@hex_draw,@hex_key,@nop_k
.word @st_init,@st_draw,@st_key,@st_tick
.word @nn_init,@nn_draw,@nn_key,@nn_tick
.word @ut_init,@ut_draw,@ut_key,@ut_tick
.word @br_init,@br_draw,@br_key,@nop_k
.word @dbg_init,@term_draw,@dbg_key,@nop_k
.word @nop_k,@apps_draw,@apps_key,@nop_k
nop_k:
RET
; Native application browser (kind 9); independent of the network browser.
; A singleton window; touch and number keys dispatch the same app kinds.
t_apps:
.str "APPLICATIONS"
s_apps:
.str "1  Terminal\n2  Lattice\n3  System Monitor\n4  Hex Viewer\n5  Settings\n6  Network\n7  System Utilities\n8  Network Browser"
apps_draw:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@apps_id
CALL @g_clr
LD r1,r0,@apps_id
CALL @wm_wbase
LD r2,r1,#W_Y
MOVI r3,24
ADD r2,r2,r3
LD r1,r1,#W_X
MOVI r3,12
ADD r1,r1,r3
MOVI r3,@s_apps
MOVI r4,#C_TXT
CALL @fb_text7
SUB r14,r14,r13
LD r15,r14,0
RET
apps_key:
; A menu selection dismisses the browser before raising or creating the
; chosen app. The clipped close repaint restores whatever the menu covered,
; so an existing app can then be raised without repainting its whole body.
MOVI r4,49
CMP r3,r4
RET[LT]
MOVI r5,56
CMP r3,r5
RET[GT]
; wm_kcall entered this callback with CALLR, so r15 is its return address.
; Preserve it across the close; otherwise the tail call to gui_single would
; return here and dispatch the same selection forever.
ST r15,r0,@ak_ret
ST r3,r0,@ak_key
CALL @wm_close
LD r3,r0,@ak_key
LD r15,r0,@ak_ret
MOVI r4,49
SUB r1,r3,r4
JMP @gui_single
ak_ret:
.word 0
ak_key:
.word 0
apps_id:
.word 0
; ---- global key handling ----
g_onkey:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@g_key
LD r2,r0,@st_pend
CMP r2,r0
JMP[EQ] @gk_np
CALL @st_pendkey
JMP @gk_ret
gk_np:
MOVI r2,0x101
CMP r1,r2
JMP[NE] @gk_f1_done
MOVI r1,9
CALL @gui_single
JMP @gk_ret
gk_f1_done:
MOVI r2,0x105
CMP r1,r2
JMP[NE] @gk_n5
MOVI r1,4
CALL @gui_single
JMP @gk_ret
gk_n5:
MOVI r2,0x106
CMP r1,r2
JMP[NE] @gk_n6
MOVI r1,5
CALL @gui_single
JMP @gk_ret
gk_n6:
MOVI r2,0x107
CMP r1,r2
JMP[NE] @gk_n7
MOVI r1,6
CALL @gui_single
JMP @gk_ret
gk_n7:
MOVI r2,0x102
CMP r1,r2
JMP[NE] @gk_notf3
LD r2,r0,@g_move
MOVI r3,1
BOOL.6 r2,r2,r3
ST r2,r0,@g_move
CALL @g_bar
JMP @gk_ret
gk_notf3:
MOVI r2,0x103
CMP r1,r2
JMP[NE] @gk_notmove
CALL @g_enlarge
JMP @gk_ret
gk_notmove:
MOVI r2,27
CMP r1,r2
JMP[NE] @gk_notesc
CALL @wm_top
MOVI r2,0xFFFF
CMP r1,r2
JMP[EQ] @gk_ret
CALL @wm_close
JMP @gk_ret
gk_notesc:
MOVI r2,9
CMP r1,r2
JMP[NE] @gk_notab
CALL @wm_cycle
JMP @gk_ret
gk_notab:
LD r2,r0,@g_move
CMP r2,r0
JMP[EQ] @gk_app
CALL @g_movekey
JMP @gk_ret
gk_app:
CALL @wm_top
MOVI r2,0xFFFF
CMP r1,r2
JMP[EQ] @gk_ret
MOVI r2,2
LD r3,r0,@g_key
CALL @wm_kcall
gk_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
; ---- F3: enlarge/restore the focused window. Monitor fits its content (250x96), every other kind fills the screen ----
g_enlarge:
ST r15,r14,0
ADD r14,r14,r13
CALL @wm_top
MOVI r2,0xFFFF
CMP r1,r2
JMP[EQ] @ge_ret
ST r1,r0,@ge_id
CALL @wm_wbase
LD r3,r1,#W_KIND
MOVI r2,0
MOVI r4,2
CMP r3,r4
JMP[NE] @ge_go
MOVI r2,250
MOVI r3,96
JMP @ge_call
ge_go:
MOVI r3,0
ge_call:
LD r1,r0,@ge_id
CALL @wm_enlarge
ge_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
ge_id:
.word 0
; ---- move mode: arrows move the focused window by 8 px, ENTER leaves ----
g_movekey:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@g_key
MOVI r2,13
CMP r1,r2
JMP[NE] @gm_arrows
ST r0,r0,@g_move
CALL @g_bar
JMP @gm_ret
gm_arrows:
CALL @wm_top
MOVI r2,0xFFFF
CMP r1,r2
JMP[EQ] @gm_ret
CALL @wm_wbase
LD r3,r1,#W_X
LD r4,r1,#W_Y
LD r5,r1,#W_W
LD r6,r1,#W_H
LD r7,r0,@g_key
LD r8,r1,#W_FLAGS
CMP r8,r0
JMP[NE] @gm_ret
MOVI r8,0x110
CMP r7,r8
JMP[EQ] @gm_up
MOVI r8,0x111
CMP r7,r8
JMP[EQ] @gm_down
MOVI r8,0x112
CMP r7,r8
JMP[EQ] @gm_left
MOVI r8,0x113
CMP r7,r8
JMP[EQ] @gm_right
JMP @gm_ret
gm_up:
MOVI r8,#TOPH
ADD r8,r8,r13
CMP r4,r8
JMP[LT] @gm_ret
MOVI r8,8
SUB r4,r4,r8
JMP @gm_store
gm_down:
MOVI r8,8
ADD r9,r4,r6
ADD r9,r9,r8
LD r10,r0,@fb_h
CMP r9,r10
JMP[GT] @gm_ret
ADD r4,r4,r8
JMP @gm_store
gm_left:
MOVI r8,8
CMP r3,r8
JMP[LT] @gm_ret
SUB r3,r3,r8
JMP @gm_store
gm_right:
MOVI r8,8
ADD r9,r3,r5
ADD r9,r9,r8
LD r10,r0,@fb_w
CMP r9,r10
JMP[GT] @gm_ret
ADD r3,r3,r8
gm_store:
ST r3,r1,#W_X
ST r4,r1,#W_Y
MOVI r1,1
ST r1,r0,@wm_redraw
gm_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
; ====================== TERMINAL (virtual console) ======================
; A0 cols  A1 rows  A2 cursor col  A3 cursor row  A4 scrolled flag
term_init:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@ti_id
ST r0,r0,@g_vc_live
CALL @term_fit
LD r1,r0,@ti_id
MOVI r2,@s_banner
CALL @vc_puts
SUB r14,r14,r13
LD r15,r14,0
RET
ti_id:
.word 0
; ---- term_fit: r1=id. cols = (W-4)/8 (max VCW), rows = (H-20)/13 (max 64), cursor clamped. Derived from the window size at every draw. ----
term_fit:
ST r15,r14,0
ADD r14,r14,r13
CALL @wm_wbase
LD r2,r1,#W_W
MOVI r3,4
SUB r2,r2,r3
SHR r2,r2,3
MOVI r3,#VCW
CMP r2,r3
JMP[LE] @tf_c
ADD r2,r3,r0
tf_c:
ST r2,r1,#W_A0
LD r4,r1,#W_A2
CMP r4,r2
JMP[LT] @tf_k
SUB r4,r2,r13
ST r4,r1,#W_A2
tf_k:
LD r2,r1,#W_H
MOVI r3,20
SUB r2,r2,r3
MOVI r3,13
DIVU r2,r2,r3
MOVI r3,64
CMP r2,r3
JMP[LE] @tf_r
ADD r2,r3,r0
tf_r:
ST r2,r1,#W_A1
LD r4,r1,#W_A3
CMP r4,r2
JMP[LT] @tf_d
SUB r4,r2,r13
ST r4,r1,#W_A3
tf_d:
SUB r14,r14,r13
LD r15,r14,0
RET
; ---- g_clr: r1=id. Clear the body (x+2,y+18,w-4,h-20) to C_BODY ----
g_clr:
ST r15,r14,0
ADD r14,r14,r13
CALL @wm_wbase
LD r2,r1,#W_Y
LD r3,r1,#W_W
LD r4,r1,#W_H
LD r1,r1,#W_X
MOVI r5,2
ADD r1,r1,r5
MOVI r5,18
ADD r2,r2,r5
MOVI r5,4
SUB r3,r3,r5
MOVI r5,20
SUB r4,r4,r5
MOVI r5,#C_BODY
CALL @wm_rect
SUB r14,r14,r13
LD r15,r14,0
RET
s_banner:
.str "NaN/0S TERMINAL\nNANIX POSIX shell\nh = help\n> "
; ---- vc_line_lock/unlock: serialize whole Terminal input/output lines ----
vc_line_lock:
LD r3,r0,@g_line_lock
CMP r3,r0
JMP[EQ] @vll_ok
SVC 0
JMP @vc_line_lock
vll_ok:
MOVI r3,1
ST r3,r0,@g_line_lock
RET
vc_line_unlock:
ST r0,r0,@g_line_lock
RET

; ---- vc_putc: r1=id r2=char ----
vc_putc:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@vp_id
ST r2,r0,@vp_ch
LD r3,r0,@g_vc_hold
CMP r3,r0
JMP[NE] @vc_locked
vc_lock:
LD r3,r0,@g_vc_lock
CMP r3,r0
JMP[EQ] @vc_locked
SVC 0
JMP @vc_lock
vc_locked:
MOVI r3,1
ST r3,r0,@g_vc_lock
CALL @wm_wbase
ST r1,r0,@vp_wb
LD r2,r0,@vp_ch
MOVI r3,10
CMP r2,r3
JMP[EQ] @vp_nl
MOVI r3,13
CMP r2,r3
JMP[EQ] @vp_nl
MOVI r3,8
CMP r2,r3
JMP[EQ] @vp_bs
LD r1,r0,@vp_id
CALL @wm_vbuf
LD r4,r0,@vp_wb
LD r5,r4,#W_A3
MOVI r6,#VCW
MUL r5,r5,r6
LD r6,r4,#W_A2
ADD r5,r5,r6
ADD r5,r1,r5
LD r2,r0,@vp_ch
ST r2,r5,0
; Paint the one changed cell immediately; full-window redraws are reserved
; for expose/resize/scroll, so shell output no longer waves cell-by-cell.
LD r5,r0,@g_vc_live
CMP r5,r0
JMP[EQ] @vp_no_paint
MOVI r5,#GUI_TERM_OVERLAY
CMP r5,r0
JMP[NE] @vp_no_paint
LD r1,r0,@vp_id
LD r4,r0,@vp_wb
LD r2,r4,#W_A2
LD r3,r4,#W_A3
LD r4,r0,@vp_ch
MOVI r5,#C_TXT
CALL @vc_cell
vp_no_paint:
LD r4,r0,@vp_wb
LD r6,r4,#W_A2
ADD r6,r6,r13
ST r6,r4,#W_A2
LD r7,r4,#W_A0
CMP r6,r7
JMP[LT] @vp_done
vp_nl:
LD r4,r0,@vp_wb
ST r0,r4,#W_A2
LD r5,r4,#W_A3
ADD r5,r5,r13
LD r6,r4,#W_A1
CMP r5,r6
JMP[LT] @vp_nl2
SUB r5,r6,r13
ST r5,r4,#W_A3
MOVI r7,1
ST r7,r4,#W_A4
LD r1,r0,@vp_id
CALL @wm_vbuf
LD r4,r0,@vp_wb
LD r6,r4,#W_A1
SUB r6,r6,r13
MOVI r7,#VCW
MUL r6,r6,r7
ADD r2,r1,r7
BCOPY r1,r2,r6
LD r5,r4,#W_A3
MOVI r7,#VCW
MUL r5,r5,r7
ADD r5,r1,r5
MOVI r2,0
MOVI r3,#VCW
BFILL r5,r2,r3
MOVI r5,#GUI_TERM_OVERLAY
CMP r5,r0
JMP[NE] @vp_done
LD r1,r0,@vp_id
CALL @term_scroll
JMP @vp_done
vp_nl2:
ST r5,r4,#W_A3
JMP @vp_done
vp_bs:
LD r4,r0,@vp_wb
LD r6,r4,#W_A2
MOVI r7,2
CMP r6,r7
JMP[LE] @vp_done
SUB r6,r6,r13
ST r6,r4,#W_A2
LD r1,r0,@vp_id
CALL @wm_vbuf
LD r4,r0,@vp_wb
LD r5,r4,#W_A3
MOVI r7,#VCW
MUL r5,r5,r7
LD r6,r4,#W_A2
ADD r5,r5,r6
ADD r5,r1,r5
ST r0,r5,0
LD r5,r0,@g_vc_live
CMP r5,r0
JMP[EQ] @vp_done
LD r1,r0,@vp_id
LD r4,r0,@vp_wb
LD r2,r4,#W_A2
LD r3,r4,#W_A3
MOVI r4,32
MOVI r5,#C_TXT
CALL @vc_cell
vp_done:
LD r3,r0,@g_vc_hold
CMP r3,r0
JMP[NE] @vp_done_ret
ST r0,r0,@g_vc_lock
vp_done_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
vp_id:
.word 0
vp_ch:
.word 0
vp_wb:
.word 0
; ---- vc_puts: r1=id r2=string (word address, packed 4 bytes/word) ----
vc_puts:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@vs_id
SHL r2,r2,2
ST r2,r0,@vs_p
vs_loop:
LD r2,r0,@vs_p
LDB r3,r2,0
CMP r3,r0
JMP[EQ] @vs_done_cart
ADD r2,r2,r13
ST r2,r0,@vs_p
LD r1,r0,@vs_id
ADD r2,r3,r0
CALL @vc_putc
JMP @vs_loop
vs_done_cart:
SUB r14,r14,r13
LD r15,r14,0
RET
vs_id:
.word 0
vs_p:
.word 0
; ---- vc_cell: r1=id r2=col r3=row r4=char r5=colour : clear an 8x13 cell, draw the NaNGlyph ----
vc_cell:
ST r0,r0,@vl_skip_clear
JMP @vl_entry
; Full body already cleared; draw only nonblank glyphs.
vc_cell_on_clear:
ST r13,r0,@vl_skip_clear
vl_entry:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,@vl_c
ST r3,r0,@vl_r
ST r4,r0,@vl_ch
ST r5,r0,@vl_col
CALL @wm_wbase
LD r2,r1,#W_X
LD r3,r1,#W_Y
MOVI r6,2
ADD r2,r2,r6
MOVI r6,18
ADD r3,r3,r6
LD r4,r0,@vl_c
MOVI r5,8
MUL r4,r4,r5
ADD r2,r2,r4
LD r4,r0,@vl_r
MOVI r5,13
MUL r4,r4,r5
ADD r3,r3,r4
ST r2,r0,@vl_x
ST r3,r0,@vl_y
LD r6,r0,@vl_skip_clear
CMP r6,r0
JMP[NE] @vl_glyph
ADD r1,r2,r0
ADD r2,r3,r0
MOVI r3,8
MOVI r4,13
MOVI r5,#C_BODY
CALL @wm_rect
vl_glyph:
LD r3,r0,@vl_ch
MOVI r4,32
CMP r3,r4
JMP[LE] @vl_done
LD r1,r0,@vl_x
LD r2,r0,@vl_y
LD r4,r0,@vl_col
CALL @fb_char7
vl_done:
SUB r14,r14,r13
LD r15,r14,0
RET
vl_skip_clear:
.word 0
vl_c:
.word 0
vl_r:
.word 0
vl_ch:
.word 0
vl_col:
.word 0
vl_x:
.word 0
vl_y:
.word 0
; ---- term_cursor: r1=id -> draw '_' at the cursor ----
term_cursor:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@tc_id
CALL @wm_wbase
LD r2,r1,#W_A2
LD r3,r1,#W_A3
LD r1,r0,@tc_id
MOVI r4,95
MOVI r5,10
CALL @vc_cell
SUB r14,r14,r13
LD r15,r14,0
RET
tc_id:
.word 0
; ---- term_scroll: r1=id. Blit the live body up one text row and clear the
; bottom row.  This replaces the full 128x64 cell redraw that used to make
; scrolling shell output visibly wave from top to bottom. ----
term_scroll:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@ts_id
LD r2,r0,@g_vc_live
CMP r2,r0
JMP[EQ] @ts_full
LD r1,r0,@ts_id
CALL @wm_top
LD r2,r0,@ts_id
CMP r1,r2
JMP[NE] @ts_full
; A live toast/notice is drawn above the window stack; a raw blit would
; smear it.  Fall back to the complete redraw in that rare case.
LD r2,r0,@wm_notice_ticks
CMP r2,r0
JMP[NE] @ts_full
LD r1,r0,@ts_id
CALL @wm_wbase
ST r1,r0,@ts_wb
LD r2,r1,#W_X
ADD r2,r2,r13
ADD r2,r2,r13
ST r2,r0,@ts_x
LD r3,r1,#W_Y
MOVI r4,18
ADD r3,r3,r4
ST r3,r0,@ts_y
LD r4,r1,#W_A0
MOVI r5,8
MUL r4,r4,r5
ST r4,r0,@ts_bw
LD r5,r1,#W_A1
MOVI r6,13
MUL r5,r5,r6
; Refuse the fast path if any part of the body is off-screen or crosses
; the framebuffer edge; the old rect path remains the safe fallback.
LD r6,r0,@fb_w
LD r7,r0,@ts_x
ADD r7,r7,r4
CMP r7,r6
JMP[GT] @ts_full
LD r6,r0,@fb_h
LD r7,r0,@ts_y
ADD r7,r7,r5
CMP r7,r6
JMP[GT] @ts_full
LD r6,r0,@ts_x
CMP r6,r0
JMP[LT] @ts_full
LD r6,r0,@ts_y
CMP r6,r0
JMP[LT] @ts_full
; scanlines = (rows - 1) * 13
MOVI r6,13
SUB r5,r5,r6
ST r5,r0,@ts_n
CMP r5,r0
JMP[LE] @ts_full
LD r6,r0,@fb_w
LD r3,r0,@ts_y
MUL r3,r3,r6
LD r2,r0,@ts_x
ADD r3,r3,r2
ST r3,r0,@ts_dst
MOVI r7,13
MUL r7,r7,r6
ADD r7,r7,r3
ST r7,r0,@ts_src
ts_loop:
LD r2,r0,@ts_dst
LD r3,r0,@ts_src
LD r4,r0,@ts_bw
FBCOPY r4,r2,r3
LD r6,r0,@fb_w
LD r2,r0,@ts_dst
ADD r2,r2,r6
ST r2,r0,@ts_dst
LD r3,r0,@ts_src
ADD r3,r3,r6
ST r3,r0,@ts_src
LD r4,r0,@ts_n
SUB r4,r4,r13
ST r4,r0,@ts_n
JMP[NE] @ts_loop
; Clear the newly exposed bottom text row, then restore the cursor.
LD r1,r0,@ts_wb
LD r2,r0,@ts_y
LD r3,r1,#W_A1
MOVI r4,13
MUL r3,r3,r4
SUB r3,r3,r4
ADD r2,r2,r3
LD r1,r0,@ts_x
LD r3,r0,@ts_bw
MOVI r4,13
MOVI r5,#C_BODY
CALL @wm_rect
LD r1,r0,@ts_id
CALL @term_cursor
JMP @ts_done
ts_full:
LD r1,r0,@ts_id
CALL @term_draw
ts_done:
SUB r14,r14,r13
LD r15,r14,0
RET
ts_id:
.word 0
ts_wb:
.word 0
ts_x:
.word 0
ts_y:
.word 0
ts_bw:
.word 0
ts_n:
.word 0
ts_dst:
.word 0
ts_src:
.word 0
; ---- term_draw: r1=id, full body redraw ----
term_draw:
ST r15,r14,0
ADD r14,r14,r13
MOVI r5,1
ST r5,r0,@g_vc_live
ST r1,r0,@td_id
CALL @term_fit
LD r1,r0,@td_id
CALL @g_clr
LD r1,r0,@td_id
CALL @wm_wbase
ST r1,r0,@td_wb
LD r1,r0,@td_id
CALL @wm_vbuf
ST r1,r0,@td_buf
ST r0,r0,@td_r
td_row:
LD r4,r0,@td_wb
LD r1,r0,@td_r
LD r2,r4,#W_A1
CMP r1,r2
JMP[GE] @td_cur
ST r0,r0,@td_c
td_col:
LD r4,r0,@td_wb
LD r1,r0,@td_c
LD r2,r4,#W_A0
CMP r1,r2
JMP[GE] @td_nextrow
LD r2,r0,@td_r
MOVI r3,#VCW
MUL r2,r2,r3
ADD r2,r2,r1
LD r3,r0,@td_buf
ADD r2,r2,r3
LD r4,r2,0
MOVI r5,32
CMP r4,r5
JMP[LE] @td_skip
LD r1,r0,@td_id
LD r2,r0,@td_c
LD r3,r0,@td_r
MOVI r5,#C_TXT
CALL @vc_cell_on_clear
td_skip:
LD r1,r0,@td_c
ADD r1,r1,r13
ST r1,r0,@td_c
JMP @td_col
td_nextrow:
LD r1,r0,@td_r
ADD r1,r1,r13
ST r1,r0,@td_r
JMP @td_row
td_cur:
LD r1,r0,@td_id
CALL @term_cursor
SUB r14,r14,r13
LD r15,r14,0
RET
td_id:
.word 0
td_wb:
.word 0
td_buf:
.word 0
td_r:
.word 0
td_c:
.word 0
; ---- term_key: r1=id r3=key ----
term_key:
ST r15,r14,0
ADD r14,r14,r13
; A shell write burst holds the vc lock; wait before echoing a key cell.
tk_hold_wait:
LD r4,r0,@g_vc_hold
CMP r4,r0
JMP[EQ] @tk_hold_ok
SVC 0
JMP @tk_hold_wait
tk_hold_ok:
ST r1,r0,@tk_id
ST r3,r0,@tk_k
LD r4,r0,@g_shell_busy
CMP r4,r0
JMP[EQ] @tk_key_nostart
LD r4,r0,@g_in_active
CMP r4,r0
JMP[NE] @tk_key_active
CALL @vc_line_lock
CALL @wm_wbase
LD r4,r1,#W_A2
ST r4,r0,@g_in_start
MOVI r4,1
ST r4,r0,@g_in_active
JMP @tk_key_nostart
tk_key_active:
tk_key_nostart:
LD r3,r0,@tk_k
MOVI r4,13
CMP r3,r4
JMP[EQ] @tk_enter
MOVI r4,8
CMP r3,r4
JMP[EQ] @tk_bs
MOVI r4,32
CMP r3,r4
JMP[LT] @tk_ret
MOVI r4,126
CMP r3,r4
JMP[GT] @tk_ret
; printable
CALL @wm_wbase
LD r2,r1,#W_A2
LD r3,r1,#W_A3
ST r2,r0,@tk_c
ST r3,r0,@tk_r
ST r0,r1,#W_A4
LD r1,r0,@tk_id
LD r2,r0,@tk_k
CALL @vc_putc
LD r1,r0,@tk_id
CALL @wm_wbase
LD r5,r1,#W_A4
CMP r5,r0
JMP[NE] @tk_full
LD r5,r0,@g_vc_live
CMP r5,r0
JMP[EQ] @tk_key_draw
MOVI r5,#GUI_TERM_OVERLAY
CMP r5,r0
JMP[EQ] @tk_key_cursor
tk_key_draw:
LD r1,r0,@tk_id
LD r2,r0,@tk_c
LD r3,r0,@tk_r
LD r4,r0,@tk_k
MOVI r5,#C_TXT
CALL @vc_cell
tk_key_cursor:
LD r1,r0,@tk_id
CALL @term_cursor
JMP @tk_ret
tk_full:
LD r1,r0,@tk_id
CALL @wm_wbase
ST r0,r1,#W_A4
LD r1,r0,@tk_id
CALL @term_draw
JMP @tk_ret
tk_bs:
CALL @wm_wbase
LD r2,r1,#W_A2
LD r3,r1,#W_A3
MOVI r5,2
CMP r2,r5
JMP[LE] @tk_ret
LD r1,r0,@tk_id
MOVI r4,0
MOVI r5,#C_TXT
CALL @vc_cell
LD r1,r0,@tk_id
MOVI r2,8
CALL @vc_putc
LD r1,r0,@tk_id
CALL @term_cursor
JMP @tk_ret
tk_enter:
LD r5,r0,@ce_mode
CMP r5,r0
JMP[EQ] @tk_line_mode
CALL @ce_enter
LD r1,r0,@tk_id
CALL @term_draw
JMP @tk_ret
tk_line_mode:
; While the shell runs, the same Terminal row is a stdin record, not a new
; command: slice from the first key column and do not expect "> ".
LD r5,r0,@g_shell_busy
CMP r5,r0
JMP[EQ] @tk_lm_cmd
LD r5,r0,@g_in_start
ST r5,r0,@fs_pcol
ST r0,r0,@fs_rprompt
JMP @tk_lm_read
tk_lm_cmd:
MOVI r5,2
ST r5,r0,@fs_rprompt
tk_lm_read:
CALL @fs_readline
; End the echoed line before either the full-line dispatcher or the
; single-letter legacy command runs.  This is the line discipline for the
; NANIX POSIX shell inside the NaN/0S Terminal.
LD r1,r0,@tk_id
MOVI r2,10
CALL @vc_putc
; When the kernel boot created PID 2, the Terminal is the emulator and
; PID 2 is the shell.  Hand the completed line over and yield until the
; shell has written its output.
LD r1,r0,@g_shell_pid
CMP r1,r0
JMP[EQ] @tk_line_local
LD r5,r0,@g_shell_busy
CMP r5,r0
JMP[EQ] @tk_lm_shell_cmd
; busy: this line belongs on fd 0, not in the command parser.  Wait until
; the shell has consumed the previous line so INB is never overwritten.
tk_lm_store_wait:
LD r5,r0,@g_stdin_ready
CMP r5,r0
JMP[EQ] @tk_lm_store
LD r5,r0,@g_shell_done
CMP r5,r0
JMP[NE] @tk_lm_store
LD r5,r0,@g_shell_busy
CMP r5,r0
JMP[EQ] @tk_lm_store
MOVI r1,1
SVC 24
JMP @tk_lm_store_wait
tk_lm_store:
CALL @fs_stdin_store
ST r0,r0,@g_in_active
CALL @vc_line_unlock
JMP @tk_ret
tk_lm_shell_cmd:
; A one-letter line is a legacy Terminal command (h c v ... e q), not a
; shell command.  Keep it in the desktop process even while PID 2 runs.
LA r1,#FNB
LDB r4,r1,0
LDB r5,r1,1
CMP r5,r0
JMP[EQ] @tk_lm_single
MOVI r6,10
CMP r5,r6
JMP[NE] @tk_lm_handoff
tk_lm_single:
MOVI r5,97
CMP r4,r5
JMP[LT] @tk_lm_handoff
MOVI r5,122
CMP r4,r5
JMP[GT] @tk_lm_handoff
LD r1,r0,@tk_id
CALL @term_cmd
JMP @tk_cmd_post
tk_lm_handoff:
ST r0,r0,@g_shell_done
MOVI r1,1
ST r1,r0,@g_shell_req
MOVI r1,1
ST r1,r0,@g_shell_busy
ST r0,r0,@g_in_active
tk_shell_wait:
; Only service keys while a command is actually blocked in fd 0.  Otherwise
; leave normal command type-ahead in the keyboard ring, as before.
LD r5,r0,@g_stdin_want
CMP r5,r0
JMP[EQ] @tk_sw_busy
; A command blocked on stdin must display its completed prompt, even
; though the command itself has not returned.
CALL @g64_mode
CALL @kbd_poll
CALL @kbd_get
MOVI r4,0xFFFF
BOOL.8 r1,r1,r4
CMP r1,r0
JMP[EQ] @tk_sw_yield
ST r1,r0,@g_key
LA r12,0xE8000
ST r13,r12,8
CALL @g_onkey
JMP @tk_sw_yield
tk_sw_busy:
LA r12,0xE8000
ST r13,r12,8
tk_sw_yield:
SVC 0
LD r1,r0,@g_shell_done
CMP r1,r0
JMP[EQ] @tk_shell_wait
ST r0,r0,@g_shell_done
ST r0,r0,@g_shell_busy
JMP @tk_line_prompt
tk_line_local:
CALL @fs_dispatch
CMP r1,r0
JMP[EQ] @tk_enter_normal
tk_line_prompt:
LA r12,0xE8000
ST r13,r12,8
; Browser builds normally let the page's overlay publish the buffered text.
; If the overlay is unavailable, this full draw is the fallback: the command
; output appears at the prompt instead of waiting for a user tap.
MOVI r5,#GUI_TERM_OVERLAY
CMP r5,r0
JMP[EQ] @tk_prompt_draw
LD r1,r0,@tk_id
CALL @term_draw
tk_prompt_draw:
LD r1,r0,@tk_id
CALL @wm_wbase
LD r5,r1,#W_A2
ST r5,r0,@fs_pcol
MOVI r5,2
ST r5,r0,@fs_rprompt
LD r1,r0,@tk_id
MOVI r2,@fs_s_prompt
CALL @vc_puts
LD r1,r0,@tk_id
CALL @wm_wbase
ST r0,r1,#W_A4
LD r1,r0,@tk_id
CALL @term_cursor
JMP @tk_ret
tk_enter_normal:
CALL @wm_wbase
LD r5,r1,#W_A3
MOVI r6,#VCW
MUL r5,r5,r6
MOVI r6,2
ADD r5,r5,r6
ST r5,r0,@tk_off
LD r1,r0,@tk_id
CALL @wm_vbuf
LD r5,r0,@tk_off
ADD r5,r1,r5
LD r4,r5,0
MOVI r6,65
CMP r4,r6
JMP[LT] @tk_lc
MOVI r6,90
CMP r4,r6
JMP[GT] @tk_lc
MOVI r6,32
ADD r4,r4,r6
tk_lc:
ST r4,r0,@tk_cmd
tk_docmd:
LD r1,r0,@tk_id
LD r4,r0,@tk_cmd
CALL @term_cmd
tk_cmd_post:
LD r1,r0,@tk_id
CALL @wm_wbase
ST r0,r1,#W_A4
LD r1,r0,@tk_id
CALL @wm_wbase
LD r2,r1,#W_A2
CMP r2,r0
JMP[NE] @tk_nopr
LD r1,r0,@tk_id
MOVI r2,@s_prompt
CALL @vc_puts
tk_nopr:
LD r1,r0,@tk_id
CALL @term_draw
tk_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
tk_id:
.word 0
tk_k:
.word 0
tk_c:
.word 0
tk_r:
.word 0
tk_off:
.word 0
tk_cmd:
.word 0
s_prompt:
.str "> "
; ---- term_cmd: r1=id r4=command char ----
term_cmd:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@tm_id
CMP r4,r0
JMP[EQ] @tm_done
MOVI r5,104
CMP r4,r5
JMP[EQ] @tm_help
MOVI r5,118
CMP r4,r5
JMP[EQ] @tm_ver
MOVI r5,99
CMP r4,r5
JMP[EQ] @tm_clear
MOVI r5,119
CMP r4,r5
JMP[EQ] @tm_wins
MOVI r5,108
CMP r4,r5
JMP[EQ] @tm_lat
MOVI r5,109
CMP r4,r5
JMP[EQ] @tm_mon
MOVI r5,120
CMP r4,r5
JMP[EQ] @tm_hex
MOVI r5,116
CMP r4,r5
JMP[EQ] @tm_term
MOVI r5,113
CMP r4,r5
JMP[EQ] @tm_quit
MOVI r5,115
CMP r4,r5
JMP[EQ] @tm_set
MOVI r5,110
CMP r4,r5
JMP[EQ] @tm_net
MOVI r5,117
CMP r4,r5
JMP[EQ] @tm_utl
MOVI r5,102
CMP r4,r5
JMP[EQ] @tm_nsh
MOVI r5,98
CMP r4,r5
JMP[EQ] @tm_br
MOVI r5,101
CMP r4,r5
JMP[EQ] @tm_exec
MOVI r2,@s_guess_unk
CALL @vc_puts
JMP @tm_done
tm_help:
MOVI r2,@s_help
CALL @vc_puts
JMP @tm_done
tm_ver:
MOVI r2,@s_ver
CALL @vc_puts
JMP @tm_done
tm_clear:
CALL @wm_vbuf
MOVI r2,0
MOVI r3,8192
BFILL r1,r2,r3
LD r1,r0,@tm_id
CALL @wm_wbase
ST r0,r1,#W_A2
ST r0,r1,#W_A3
JMP @tm_done
tm_wins:
LD r1,r0,@tm_id
MOVI r2,@s_wins
CALL @vc_puts
LD r3,r0,@wm_zn
MOVI r4,48
ADD r2,r3,r4
LD r1,r0,@tm_id
CALL @vc_putc
LD r1,r0,@tm_id
MOVI r2,10
CALL @vc_putc
JMP @tm_done
tm_lat:
MOVI r1,1
CALL @gui_open_new
JMP @tm_done
tm_mon:
MOVI r1,2
CALL @gui_open_new
JMP @tm_done
tm_hex:
MOVI r1,3
CALL @gui_open_new
JMP @tm_done
tm_term:
MOVI r1,0
CALL @gui_open_new
JMP @tm_done
tm_set:
MOVI r1,4
CALL @gui_single
JMP @tm_done
tm_net:
MOVI r1,7
CALL @gui_open_new
JMP @tm_done
tm_utl:
MOVI r1,6
CALL @gui_single
JMP @tm_done
tm_quit:
MOVI r1,1
ST r1,r0,@g_quit
JMP @tm_done
tm_br:
MOVI r1,7
CALL @gui_open_new
JMP @tm_done
tm_nsh:
MOVI r1,4800
MOVI r2,10
ST r2,r1,0
MOVI r1,1
ST r1,r0,@g_quit
JMP @tm_done
; e: compile and run the embedded C demo inside THIS terminal window.
; The ncc front end is raw NaN16 (src/lib/ncc.nas, above the 64K cart); ncc_out routes every
; character it prints back into the focused terminal's virtual console.
tm_exec:
MOVI r1,1
ST r1,r0,@ce_mode
ST r0,r0,@ce_len
LD r1,r0,@tm_id
MOVI r2,@s_ce_help
CALL @vc_puts
JMP @tm_done

; ---- C source editor ------------------------------------------------
; Type C lines in the terminal. Lines are accumulated at CE_BUF (packed
; 4 bytes/word). Dot commands: .run .demo .clear .quit.
ce_begin_run:
LD r1,r0,@ce_old
ST r1,r0,@ce_len
LA r2,#CEB
ADD r2,r2,r1
STB r0,r2,0
CMP r1,r0
JMP[EQ] @ce_prompt
ST r0,r0,@ce_mode
LD r1,r0,@tk_id
ST r1,r0,@gco_id
LA r1,@gui_c_out
LA r2,@ncc_out
ST r1,r2,0
LA r1,#CEB
LA r2,#EXB
CALL @fs_expand
LA r1,#EXP_BUF
CALL @ncc_compile
CALL @ncc_run
LA r2,@ncc_out
ST r0,r2,0
JMP @ce_prompt

ce_begin_demo:
ST r0,r0,@ce_mode
LD r1,r0,@tk_id
ST r1,r0,@gco_id
LA r1,@gui_c_out
LA r2,@ncc_out
ST r1,r2,0
LA r1,@ncc_demo_src
CALL @ncc_compile
CALL @ncc_run
LA r2,@ncc_out
ST r0,r2,0
JMP @ce_prompt

ce_prompt:
LD r1,r0,@tk_id
MOVI r2,10
CALL @vc_putc
LD r1,r0,@tk_id
MOVI r2,@s_ce_prompt
CALL @vc_puts
LD r1,r0,@tk_id
CALL @wm_wbase
ST r0,r1,#W_A4
JMP @ce_done

; ce_streq: r1=byte ptr, r2=word addr of .str -> 1/0
ce_streq:
SHL r2,r2,2
ce_st_l:
LDB r3,r1,0
LDB r4,r2,0
CMP r3,r4
JMP[NE] @ce_st_n
CMP r4,r0
JMP[EQ] @ce_st_y
ADD r1,r1,r13
ADD r2,r2,r13
JMP @ce_st_l
ce_st_y:
MOVI r1,1
RET
ce_st_n:
MOVI r1,0
RET

ce_enter:
ST r15,r14,0
ADD r14,r14,r13
; line geometry: text starts at column 2 of the cursor row
LD r1,r0,@tk_id
CALL @wm_wbase
LD r5,r1,#W_A3
ST r5,r0,@ce_row
LD r6,r1,#W_A2
ST r6,r0,@ce_col
LD r1,r0,@tk_id
CALL @wm_vbuf
ST r1,r0,@ce_base
LD r5,r0,@ce_row
MOVI r6,#VCW
MUL r5,r5,r6
ADDI r5,r5,2
ST r5,r0,@ce_start
LD r6,r0,@ce_col
MOVI r7,2
SUB r6,r6,r7
CMP r6,r0
JMP[GE] @ce_n_ok
MOVI r6,0
ce_n_ok:
ST r6,r0,@ce_n
; destination = CEB + ce_len
LD r7,r0,@ce_len
LA r8,#CEB
ADD r8,r8,r7
ST r7,r0,@ce_old
; source = base + start
LD r3,r0,@ce_base
LD r5,r0,@ce_start
ADD r3,r3,r5
LD r6,r0,@ce_n
ce_cp_l:
CMP r6,r0
JMP[EQ] @ce_cp_d
LD r4,r3,0
STB r4,r8,0
ADD r3,r3,r13
ADD r8,r8,r13
SUB r6,r6,r13
JMP @ce_cp_l
ce_cp_d:
STB r0,r8,0
LD r7,r0,@ce_old
LD r6,r0,@ce_n
ADD r7,r7,r6
ST r7,r0,@ce_len
LA r8,#CEB
ADD r8,r8,r7
MOVI r4,10
STB r4,r8,0
ADD r7,r7,r13
ST r7,r0,@ce_len
ADD r8,r8,r13
STB r0,r8,0
; dot command?  (single-letter dispatch after '.')
LA r1,#CEB
LD r2,r0,@ce_old
ADD r1,r1,r2
LDB r3,r1,0
MOVI r4,46
CMP r3,r4
JMP[NE] @ce_text
LDB r3,r1,1
MOVI r4,114
CMP r3,r4
JMP[EQ] @ce_begin_run
MOVI r4,100
CMP r3,r4
JMP[EQ] @ce_begin_demo
MOVI r4,115
CMP r3,r4
JMP[EQ] @ce_save
MOVI r4,99
CMP r3,r4
JMP[EQ] @ce_clear
MOVI r4,113
CMP r3,r4
JMP[EQ] @ce_quit
JMP @ce_text
ce_clear:
ST r0,r0,@ce_len
LD r1,r0,@tk_id
MOVI r2,10
CALL @vc_putc
LD r1,r0,@tk_id
MOVI r2,@s_ce_cleared
CALL @vc_puts
JMP @ce_prompt
ce_quit:
ST r0,r0,@ce_mode
LD r1,r0,@tk_id
MOVI r2,10
CALL @vc_putc
LD r1,r0,@tk_id
MOVI r2,@s_ce_bye
CALL @vc_puts
JMP @ce_prompt
ce_text:
LD r1,r0,@tk_id
MOVI r2,10
CALL @vc_putc
LD r1,r0,@tk_id
MOVI r2,@s_ce_prompt
CALL @vc_puts
LD r1,r0,@tk_id
CALL @wm_wbase
ST r0,r1,#W_A4
ce_done:
SUB r14,r14,r13
LD r15,r14,0
RET

ce_mode:
.word 0
ce_len:
.word 0
ce_col:
.word 0
ce_row:
.word 0
ce_start:
.word 0
ce_base:
.word 0
ce_n:
.word 0
ce_old:
.word 0
s_ce_run:
.str ".run"
s_ce_demo:
.str ".demo"
s_ce_clear:
.str ".clear"
s_ce_quit:
.str ".quit"
s_ce_prompt:
.str "> "
s_ce_cleared:
.str "source cleared\n> "
s_ce_bye:
.str "editor closed\n> "
s_ce_help:
.str "C editor: type C lines; .run compiles+runs, .demo demo, .clear, .quit\n> "
; gui_c_out: terminal character hook. Preserves r2..r12 for the C runtime.
gui_c_out:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
ST r4,r14,0
ADD r14,r14,r13
ST r5,r14,0
ADD r14,r14,r13
ST r6,r14,0
ADD r14,r14,r13
ST r7,r14,0
ADD r14,r14,r13
ST r8,r14,0
ADD r14,r14,r13
ST r9,r14,0
ADD r14,r14,r13
ST r10,r14,0
ADD r14,r14,r13
ST r11,r14,0
ADD r14,r14,r13
ST r12,r14,0
ADD r14,r14,r13
ST r1,r0,@gco_ch
LD r1,r0,@gco_id
LD r2,r0,@gco_ch
CALL @vc_putc
SUB r14,r14,r13
LD r12,r14,0
SUB r14,r14,r13
LD r11,r14,0
SUB r14,r14,r13
LD r10,r14,0
SUB r14,r14,r13
LD r9,r14,0
SUB r14,r14,r13
LD r8,r14,0
SUB r14,r14,r13
LD r7,r14,0
SUB r14,r14,r13
LD r6,r14,0
SUB r14,r14,r13
LD r5,r14,0
SUB r14,r14,r13
LD r4,r14,0
SUB r14,r14,r13
LD r3,r14,0
SUB r14,r14,r13
LD r2,r14,0
SUB r14,r14,r13
LD r15,r14,0
RET
gco_id:
.word 0
gco_ch:
.word 0
ncc_demo_src:
.str "int fib(int n) {\n  if (n < 2) return n;\n  return fib(n - 1) + fib(n - 2);\n}\nint main(void) {\n  int a[6] = {3,1,4,1,5,9};\n  int i = 0, s = 0;\n  while (i < 6) { s += a[i]; i++; }\n  print_str(\"NaN C in the terminal\\n\");\n  print_int(fib(10)); putchar(32);\n  print_int(s); putchar(10);\n  puts(\"hello from NaN16 C\");\n  return 0;\n}\n"
tm_done:
SUB r14,r14,r13
LD r15,r14,0
RET
tm_id:
.word 0
s_help:
.str "h c v w b l m x t s n u f e q\nb browser l lattice m monitor x hex\nt term w count c clear v ver\ne C editor (.run/.demo)\ns settings n browser u utils\nf files (nsh) q quit gui\n"
s_ver:
.str "NaN/0S GUI r26\npure NaN16 wm\nNANIX POSIX services\n"
s_wins:
.str "WINDOWS "
s_guess_unk:
.str "?\n"
; ====================== r26: TEXT HELPERS, SETTINGS (F5), NaNNet (F6), UTILITIES (F7) ======================
; All pure NaN16. Text goes through NaNGlyph (fb_text7 / fb_char7); strings are 4 chars per word, so a CPUID register IS a string word.
; Scratch above the window buffers (0x40000..0x4FFFF): IDBUF 0x50000 (256 words), ATAT 0x50200 (4 slots x 16), PCIT 0x50300 (entries x 4).
.equ PCIMAX 12
.equ MODE_TMO 10000
.equ C_CY 11
.equ C_GRN 10
.equ C_DIM 8
; tx_org r1=id : tx_x = X+8, tx_y = Y+22 (text origin of the window body)
tx_org:
SHL r1,r1,5
MOVI r2,#WTL
MOVHI r2,#WTH
ADD r1,r1,r2
LD r2,r1,#W_X
MOVI r3,8
ADD r2,r2,r3
ST r2,r0,@tx_x
LD r2,r1,#W_Y
MOVI r3,22
ADD r2,r2,r3
ST r2,r0,@tx_y
RET
tx_x:
.word 0
tx_y:
.word 0
; tx_s r1=xoff r2=row r3=string r4=colour
tx_s:
ST r15,r14,0
ADD r14,r14,r13
LD r5,r0,@tx_x
ADD r1,r1,r5
MOVI r5,13
MUL r2,r2,r5
LD r5,r0,@tx_y
ADD r2,r2,r5
CALL @fb_text7
SUB r14,r14,r13
LD r15,r14,0
RET
; tx_c r1=xoff r2=row r3=ascii r4=colour
tx_c:
ST r15,r14,0
ADD r14,r14,r13
LD r5,r0,@tx_x
ADD r1,r1,r5
MOVI r5,13
MUL r2,r2,r5
LD r5,r0,@tx_y
ADD r2,r2,r5
CALL @fb_char7
SUB r14,r14,r13
LD r15,r14,0
RET
; tx_h r1=xoff r2=row r3=value r4=ndigits r5=colour (hex)
tx_h:
ST r15,r14,0
ADD r14,r14,r13
LD r6,r0,@tx_x
ADD r1,r1,r6
MOVI r6,13
MUL r2,r2,r6
LD r6,r0,@tx_y
ADD r2,r2,r6
CALL @wm_puthex
SUB r14,r14,r13
LD r15,r14,0
RET
; tx_d r1=xoff r2=row r3=value r4=colour (decimal, left aligned; leaves the end x in td2_x)
tx_d:
ST r15,r14,0
ADD r14,r14,r13
LD r5,r0,@tx_x
ADD r1,r1,r5
ST r1,r0,@td2_x
MOVI r5,13
MUL r2,r2,r5
LD r5,r0,@tx_y
ADD r2,r2,r5
ST r2,r0,@td2_y
ST r4,r0,@td2_c
MOVI r5,10
MOVI r6,0
td2_div:
MODU r7,r3,r5
DIVU r3,r3,r5
MOVI r8,@td2_b
ADD r8,r8,r6
ST r7,r8,0
ADD r6,r6,r13
CMP r3,r0
JMP[NE] @td2_div
ST r6,r0,@td2_n
td2_out:
LD r6,r0,@td2_n
CMP r6,r0
JMP[EQ] @td2_done
SUB r6,r6,r13
ST r6,r0,@td2_n
MOVI r8,@td2_b
ADD r8,r8,r6
LD r3,r8,0
MOVI r5,48
ADD r3,r3,r5
LD r1,r0,@td2_x
LD r2,r0,@td2_y
LD r4,r0,@td2_c
CALL @fb_char7
LD r1,r0,@td2_x
MOVI r5,8
ADD r1,r1,r5
ST r1,r0,@td2_x
JMP @td2_out
td2_done:
SUB r14,r14,r13
LD r15,r14,0
RET
td2_x:
.word 0
td2_y:
.word 0
td2_c:
.word 0
td2_n:
.word 0
td2_b:
.word 0,0,0,0,0,0,0,0,0,0,0,0
; tx_end -> r1 = x offset just after the last tx_d number
tx_end:
LD r1,r0,@td2_x
LD r2,r0,@tx_x
SUB r1,r1,r2
RET
; tx_wh r1=xoff r2=row r3=w r4=h r5=colour of w r6=colour of h : "W x H"
tx_wh:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,@wh_r
ST r4,r0,@wh_h
ST r6,r0,@wh_ch
ADD r4,r5,r0
ST r5,r0,@wh_cw
CALL @tx_d
CALL @tx_end
ST r1,r0,@wh_x
MOVI r2,8
ADD r1,r1,r2
LD r2,r0,@wh_r
MOVI r3,120
MOVI r4,#C_DIM
CALL @tx_c
LD r1,r0,@wh_x
MOVI r2,24
ADD r1,r1,r2
LD r2,r0,@wh_r
LD r3,r0,@wh_h
LD r4,r0,@wh_ch
CALL @tx_d
SUB r14,r14,r13
LD r15,r14,0
RET
wh_r:
.word 0
wh_h:
.word 0
wh_cw:
.word 0
wh_ch:
.word 0
wh_x:
.word 0
; gui_single r1=kind : raise the live window of that kind, or open one centred below the bar
gui_single:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@gs_k
MOVI r2,0
gs_l:
MOVI r3,#MAXW
CMP r2,r3
JMP[GE] @gs_new
SHL r4,r2,5
MOVI r5,#WTL
MOVHI r5,#WTH
ADD r4,r4,r5
LD r5,r4,#W_ALIVE
CMP r5,r0
JMP[EQ] @gs_n
LD r5,r4,#W_KIND
LD r6,r0,@gs_k
CMP r5,r6
JMP[EQ] @gs_have
gs_n:
ADD r2,r2,r13
JMP @gs_l
gs_have:
ADD r1,r2,r0
CALL @wm_raise
JMP @gs_ret
gs_new:
LD r1,r0,@gs_k
SHL r4,r1,2
MOVI r5,@kdef
ADD r4,r4,r5
LD r5,r4,0
LD r6,r0,@fb_w
MOVI r2,0
CMP r6,r5
JMP[LE] @gs_go
SUB r2,r6,r5
SHR r2,r2,1
gs_go:
MOVI r3,40
CALL @gui_open_at
gs_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
gs_k:
.word 0
; ====================== NANDBG DEBUG CLI (kind 8) ======================
; A second terminal-shaped CLI. The terminal command `debug` opens it.
; It drives the resident core at 40000 against the demo target at 44000.
dbg_init:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@di_id
ST r0,r0,@rd_rd
CALL @term_fit
ST r14,r0,@dbg_sp
CALL #DBG_BEGIN
LD r14,r0,@dbg_sp
CALL @dbg_ckpt_clear
LD r1,r0,@di_id
MOVI r2,@s_dbg_banner
CALL @vc_puts
LD r1,r0,@di_id
MOVI r2,@s_dbg_prompt
CALL @vc_puts
SUB r14,r14,r13
LD r15,r14,0
RET
di_id:
.word 0

dbg_key:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@dk_id
ST r3,r0,@dk_k
MOVI r4,13
CMP r3,r4
JMP[EQ] @dk_enter
LD r1,r0,@dk_id
LD r3,r0,@dk_k
CALL @term_key
JMP @dk_ret
dk_enter:
LD r1,r0,@dk_id
ST r1,r0,@tk_id
CALL @fs_readline
CALL @dbg_echo
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
LD r1,r0,@dk_id
CALL @dbg_dispatch
CMP r1,r0
JMP[NE] @dk_ret
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
LD r1,r0,@dk_id
MOVI r2,@s_dbg_prompt
CALL @vc_puts
LD r1,r0,@dk_id
CALL @term_draw
dk_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
dk_id:
.word 0
dk_k:
.word 0

; mirror the command line to COM1 for headless gates
dbg_echo:
ST r15,r14,0
ADD r14,r14,r13
LA r1,#FNB
de_loop:
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @de_done
PUTC r2
ADD r1,r1,r13
JMP @de_loop
de_done:
MOVI r2,10
PUTC r2
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- dbg_dispatch: full-line commands from FNB -> r1=1 when the window closes
dbg_dispatch:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,0
ST r1,r0,@dd_rc

LA r1,#FNB
LA r2,@s_dbg_help
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_help
LA r1,#FNB
LA r2,@s_dbg_step
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_step
LA r1,#FNB
LA r2,@s_dbg_run
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_run
LA r1,#FNB
LA r2,@s_dbg_regs
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_regs
LA r1,#FNB
LA r2,@s_dbg_hist
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_hist
LA r1,#FNB
LA r2,@s_dbg_stack
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_stack
LA r1,#FNB
LA r2,@s_dbg_types
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_types
LA r1,#FNB
LA r2,@s_dbg_carts_cmd
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_carts
LA r1,#FNB
LA r2,@s_dbg_load
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_load
LA r1,#FNB
LA r2,@s_dbg_next
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_next
LA r1,#FNB
LA r2,@s_dbg_finish
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_finish
LA r1,#FNB
LA r2,@s_dbg_dis
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_dis
LA r1,#FNB
LA r2,@s_dbg_mem
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_mem
LA r1,#FNB
LA r2,@s_dbg_log
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_log
LA r1,#FNB
LA r2,@s_dbg_setw
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_setw
LA r1,#FNB
LA r2,@s_dbg_setc
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_setc
LA r1,#FNB
LA r2,@s_dbg_setr
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_setr
LA r1,#FNB
LA r2,@s_dbg_setm
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_setm
LA r1,#FNB
LA r2,@s_dbg_goto
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_goto
LA r1,#FNB
LA r2,@s_dbg_bpts
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_bpts
LA r1,#FNB
LA r2,@s_dbg_wpts
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_wpts
LA r1,#FNB
LA r2,@s_dbg_bpcmd
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_bp
LA r1,#FNB
LA r2,@s_dbg_wpcmd
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_wp
LA r1,#FNB
LA r2,@s_dbg_serial
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_serial
LA r1,#FNB
LA r2,@s_dbg_screen
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_screen
LA r1,#FNB
LA r2,@s_dbg_redo
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_redo
LA r1,#FNB
LA r2,@s_dbg_undo
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_undo
LA r1,#FNB
LA r2,@s_dbg_watch
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_watch
LA r1,#FNB
LA r2,@s_dbg_break
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_break
LA r1,#FNB
LA r2,@s_dbg_checkpoint
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_checkpoint
LA r1,#FNB
LA r2,@s_dbg_restore
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_restore
LA r1,#FNB
LA r2,@s_dbg_reset
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_reset
LA r1,#FNB
LA r2,@s_dbg_quit
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_quit
LA r1,#FNB
LA r2,@s_dbg_exit
CALL @fs_prefix
CMP r1,r0
JMP[NE] @dd_quit
LD r1,r0,@dk_id
MOVI r2,@s_dbg_helpfull
CALL @vc_puts
JMP @dd_done

dd_help:
LD r1,r0,@dk_id
MOVI r2,@s_dbg_helpfull
CALL @vc_puts
JMP @dd_done
dd_step:
ST r0,r0,@rd_rd
ST r14,r0,@dbg_sp
CALL #DBG_STEP
LD r14,r0,@dbg_sp
CALL @dbg_show_state
JMP @dd_done
dd_run:
ST r0,r0,@rd_rd
ST r14,r0,@dbg_sp
LA r1,1000000
CALL #DBG_RUN
LD r14,r0,@dbg_sp
CALL @dbg_show_state
JMP @dd_done
dd_regs:
CALL @dbg_regs
JMP @dd_done
dd_hist:
CALL @dbg_hist
JMP @dd_done
dd_stack:
CALL @dbg_stack
JMP @dd_done
dd_types:
CALL @dbg_types
JMP @dd_done
dd_carts:
CALL @dbg_carts
JMP @dd_done
dd_load:
ST r0,r0,@rd_rd
CALL @dbg_ckpt_clear
CALL @dbg_load
JMP @dd_done
dd_next:
ST r0,r0,@rd_rd
CALL @dbg_next
JMP @dd_done
dd_finish:
ST r0,r0,@rd_rd
CALL @dbg_finish
JMP @dd_done
dd_mem:
CALL @dbg_mem
JMP @dd_done
dd_dis:
CALL @dbg_dis
JMP @dd_done
dd_log:
CALL @dbg_log
JMP @dd_done
dd_bpts:
CALL @dbg_bps
JMP @dd_done
dd_setr:
ST r0,r0,@rd_rd
CALL @dbg_setr
JMP @dd_done
dd_setw:
ST r0,r0,@rd_rd
CALL @dbg_setw
JMP @dd_done
dd_setc:
ST r0,r0,@rd_rd
CALL @dbg_setc
JMP @dd_done
dd_setm:
ST r0,r0,@rd_rd
CALL @dbg_setm
JMP @dd_done
dd_goto:
ST r0,r0,@rd_rd
CALL @dbg_goto
JMP @dd_done
dd_wpts:
CALL @dbg_wps
JMP @dd_done
dd_bp:
CALL @dbg_bp_arg
JMP @dd_done
dd_wp:
CALL @dbg_wp_arg
JMP @dd_done
dd_undo:
CALL @dbg_undo
JMP @dd_done
dd_redo:
CALL @dbg_redo
JMP @dd_done
dd_screen:
CALL @dbg_screen
JMP @dd_done
dd_serial:
CALL @dbg_serial
JMP @dd_done
dd_break:
ST r14,r0,@dbg_sp
CALL #DBG_PC
LD r14,r0,@dbg_sp
ST r1,r0,@dd_pc
ST r14,r0,@dbg_sp
LD r1,r0,@dd_pc
CALL #DBG_BREAK
LD r14,r0,@dbg_sp
MOVI r1,0
ST r1,r0,@dd_rc
LD r1,r0,@dk_id
MOVI r2,@s_dbg_bp
CALL @vc_puts
LD r1,r0,@dk_id
LD r2,r0,@dd_pc
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
LD r2,r0,@dd_rc
CMP r2,r0
MOVI r2,@s_dbg_off
MOVI[NE] r2,@s_dbg_on
CALL @vc_puts
MOVI r1,10
PUTC r1
JMP @dd_done
dd_watch:
ST r14,r0,@dbg_sp
CALL #DBG_PC
LD r14,r0,@dbg_sp
ST r1,r0,@dd_pc
ST r14,r0,@dbg_sp
LD r1,r0,@dd_pc
CALL #DBG_WP_TOGGLE
LD r14,r0,@dbg_sp
ST r1,r0,@dd_rc
LD r1,r0,@dk_id
MOVI r2,@s_dbg_w
CALL @vc_puts
LD r1,r0,@dk_id
LD r2,r0,@dd_pc
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
LD r2,r0,@dd_rc
CMP r2,r0
MOVI r2,@s_dbg_off
MOVI[NE] r2,@s_dbg_on
CALL @vc_puts
MOVI r1,10
PUTC r1
JMP @dd_done
dd_checkpoint:
CALL @dbg_checkpoint
JMP @dd_done
dd_restore:
CALL @dbg_restore
JMP @dd_done
dd_reset:
ST r0,r0,@rd_rd
CALL @dbg_ckpt_clear
ST r14,r0,@dbg_sp
CALL #DBG_BEGIN
LD r14,r0,@dbg_sp
LD r1,r0,@dk_id
MOVI r2,@s_dbg_resetmsg
CALL @vc_puts
JMP @dd_done
dd_quit:
LD r1,r0,@dk_id
CALL @wm_close
MOVI r1,1
ST r1,r0,@dd_rc
JMP @dd_done
dd_done:
LD r1,r0,@dd_rc
SUB r14,r14,r13
LD r15,r14,0
RET
dd_rc:
.word 0
dd_pc:
.word 0
dbg_sp:
.word 0

; ---- S=<n> PC=<hex> ----
dbg_show_state:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,83
PUTC r1
LD r1,r0,@dk_id
MOVI r2,83
CALL @vc_putc
MOVI r1,61
PUTC r1
LD r1,r0,@dk_id
MOVI r2,61
CALL @vc_putc
ST r14,r0,@dbg_sp
CALL #DBG_STATUS
LD r14,r0,@dbg_sp
ST r1,r0,@ds_s
LD r1,r0,@dk_id
LD r2,r0,@ds_s
MOVI r3,1
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,32
CALL @vc_putc
MOVI r1,32
PUTC r1
MOVI r1,80
PUTC r1
MOVI r1,67
PUTC r1
MOVI r1,61
PUTC r1
LD r1,r0,@dk_id
MOVI r2,80
CALL @vc_putc
LD r1,r0,@dk_id
MOVI r2,67
CALL @vc_putc
LD r1,r0,@dk_id
MOVI r2,61
CALL @vc_putc
ST r14,r0,@dbg_sp
CALL #DBG_PC
LD r14,r0,@dbg_sp
ST r1,r0,@ds_pc
LD r1,r0,@dk_id
LD r2,r0,@ds_pc
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
MOVI r1,10
PUTC r1
SUB r14,r14,r13
LD r15,r14,0
RET
ds_s:
.word 0
ds_pc:
.word 0

; ---- dbg_puthex r1=id r2=value r3=digits ----
dbg_puthex:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@dph_id
ST r2,r0,@dph_v
ST r3,r0,@dph_n
CMP r3,r0
JMP[EQ] @dph_end
MOVI r4,1
SUB r4,r3,r4
MOVI r5,@dph_pow
ADD r5,r5,r4
LD r5,r5,0
MUL r2,r2,r5
ST r2,r0,@dph_v
dph_loop:
LD r3,r0,@dph_n
CMP r3,r0
JMP[EQ] @dph_end
LD r2,r0,@dph_v
SHR r4,r2,28
SHL r2,r2,4
ST r2,r0,@dph_v
MOVI r5,48
ADD r5,r5,r4
MOVI r6,10
CMP r4,r6
MOVI r7,7
ADD[GE] r5,r5,r7
PUTC r5
LD r1,r0,@dph_id
ADD r2,r5,r0
CALL @vc_putc
LD r3,r0,@dph_n
SUB r3,r3,r13
ST r3,r0,@dph_n
JMP @dph_loop
dph_end:
SUB r14,r14,r13
LD r15,r14,0
RET
dph_id:
.word 0
dph_v:
.word 0
dph_n:
.word 0
dph_pow:
.word 268435456,16777216,1048576,65536,4096,256,16,1

; ---- next: step over a call; finish: run until the frame returns ----
dbg_next:
ST r15,r14,0
ADD r14,r14,r13
ST r14,r0,@dbg_sp
CALL #DBG_STACK
LD r14,r0,@dbg_sp
ST r2,r0,@dn_start
MOVI r1,0
ST r1,r0,@dn_n
dn_loop:
LD r1,r0,@dn_n
LA r2,1000000
CMP r1,r2
JMP[GE] @dn_done
ADDI r1,r1,1
ST r1,r0,@dn_n
ST r14,r0,@dbg_sp
CALL #DBG_STEP
LD r14,r0,@dbg_sp
ST r1,r0,@dn_st
CMP r1,r0
JMP[NE] @dn_done
ST r14,r0,@dbg_sp
CALL #DBG_STACK
LD r14,r0,@dbg_sp
LD r1,r0,@dn_start
CMP r2,r1
JMP[LE] @dn_done
JMP @dn_loop
dn_done:
CALL @dbg_show_state
SUB r14,r14,r13
LD r15,r14,0
RET
dn_start:
.word 0
dn_n:
.word 0
dn_st:
.word 0

dbg_finish:
ST r15,r14,0
ADD r14,r14,r13
ST r14,r0,@dbg_sp
CALL #DBG_STACK
LD r14,r0,@dbg_sp
ST r2,r0,@df_start
CMP r2,r0
JMP[NE] @df_frame
ST r14,r0,@dbg_sp
LA r1,1000000
CALL #DBG_RUN
LD r14,r0,@dbg_sp
JMP @df_done
df_frame:
MOVI r1,0
ST r1,r0,@df_n
df_loop:
LD r1,r0,@df_n
LA r2,1000000
CMP r1,r2
JMP[GE] @df_done
ADDI r1,r1,1
ST r1,r0,@df_n
ST r14,r0,@dbg_sp
CALL #DBG_STEP
LD r14,r0,@dbg_sp
ST r1,r0,@df_st
CMP r1,r0
JMP[NE] @df_done
ST r14,r0,@dbg_sp
CALL #DBG_STACK
LD r14,r0,@dbg_sp
LD r1,r0,@df_start
CMP r2,r1
JMP[LT] @df_done
JMP @df_loop
df_done:
CALL @dbg_show_state
SUB r14,r14,r13
LD r15,r14,0
RET
df_start:
.word 0
df_n:
.word 0
df_st:
.word 0

; ---- target serial output, captured from PUTC ----
dbg_serial:
ST r15,r14,0
ADD r14,r14,r13
LA r1,0x61000
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@se_len
CMP r1,r0
JMP[EQ] @se_none
MOVI r1,0
ST r1,r0,@se_i
se_loop:
LD r1,r0,@se_i
LD r2,r0,@se_len
CMP r1,r2
JMP[GE] @se_done
LA r3,0x61000
ADD r3,r3,r1
ADDI r3,r3,1
ST r14,r0,@dbg_sp
ADD r1,r3,r0
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
MOVI r2,255
BOOL.8 r1,r1,r2
ST r1,r0,@se_ch
LD r2,r0,@se_ch
LD r1,r0,@dk_id
CALL @vc_putc
LD r2,r0,@se_ch
PUTC r2
LD r1,r0,@se_i
ADD r1,r1,r13
ST r1,r0,@se_i
JMP @se_loop
se_done:
JMP @se_end
se_none:
LD r1,r0,@dk_id
MOVI r2,@s_dbg_noser
CALL @vc_puts
MOVI r1,78
PUTC r1
MOVI r1,79
PUTC r1
MOVI r1,83
PUTC r1
MOVI r1,69
PUTC r1
MOVI r1,82
PUTC r1
MOVI r1,10
PUTC r1
se_end:
SUB r14,r14,r13
LD r15,r14,0
RET
se_len:
.word 0
se_i:
.word 0
se_ch:
.word 0

; ---- target text screen, captured from DISPSET/VPOKE ----
dbg_screen:
ST r15,r14,0
ADD r14,r14,r13
ST r14,r0,@dbg_sp
CALL #DBG_TBUF
LD r14,r0,@dbg_sp
ST r1,r0,@sc_ptr
MOVI r1,0
ST r1,r0,@sc_r
sc_row:
MOVI r1,0
ST r1,r0,@sc_c
sc_col:
LD r2,r0,@sc_r
MOVI r1,80
MUL r2,r2,r1
LD r3,r0,@sc_c
ADD r2,r2,r3
LD r1,r0,@sc_ptr
ADD r1,r1,r2
LD r2,r1,0
MOVI r3,255
BOOL.8 r2,r2,r3
CMP r2,r0
MOVI[EQ] r2,32
ST r2,r0,@sc_ch
LD r1,r0,@dk_id
CALL @vc_putc
LD r2,r0,@sc_ch
PUTC r2
LD r1,r0,@sc_c
ADD r1,r1,r13
ST r1,r0,@sc_c
MOVI r2,80
CMP r1,r2
JMP[LT] @sc_col
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
MOVI r1,10
PUTC r1
LD r1,r0,@sc_r
ADD r1,r1,r13
ST r1,r0,@sc_r
MOVI r2,25
CMP r1,r2
JMP[LT] @sc_row
SUB r14,r14,r13
LD r15,r14,0
RET
sc_ptr:
.word 0
sc_r:
.word 0
sc_c:
.word 0
sc_ch:
.word 0

; ---- typed arguments: setr <reg> <hex>, setm <addr> <hex>, goto <hex> ----
dbg_args_reset:
  LA r1,#FNB
dar_loop:
  LDB r2,r1,0
  CMP r2,r0
  JMP[EQ] @dar_bad
  MOVI r3,32
  CMP r2,r3
  JMP[EQ] @dar_space
  ADD r1,r1,r13
  JMP @dar_loop
dar_space:
  ADD r1,r1,r13
  LDB r2,r1,0
  CMP r2,r0
  JMP[EQ] @dar_bad
  MOVI r3,32
  CMP r2,r3
  JMP[EQ] @dar_space
  ST r1,r0,@arg_ptr
  RET
dar_bad:
  ST r1,r0,@arg_ptr
  RET

; r1 = value, r2 = 1 valid. Skips spaces and parses up to 8 hex digits.
dbg_nexthex:
  LD r1,r0,@arg_ptr
dnh_skip:
  LDB r2,r1,0
  MOVI r3,32
  CMP r2,r3
  JMP[NE] @dnh_start
  ADD r1,r1,r13
  JMP @dnh_skip
dnh_start:
  MOVI r4,0
  MOVI r8,0
dnh_loop:
  LDB r2,r1,0
  CMP r2,r0
  JMP[EQ] @dnh_done
  MOVI r3,48
  CMP r2,r3
  JMP[LT] @dnh_alpha
  MOVI r3,57
  CMP r2,r3
  JMP[GT] @dnh_alpha
  MOVI r3,48
  SUB r2,r2,r3
  JMP @dnh_digit
dnh_alpha:
  MOVI r3,65
  CMP r2,r3
  JMP[LT] @dnh_lower
  MOVI r3,70
  CMP r2,r3
  JMP[GT] @dnh_lower
  MOVI r3,55
  SUB r2,r2,r3
  JMP @dnh_digit
dnh_lower:
  MOVI r3,97
  CMP r2,r3
  JMP[LT] @dnh_done
  MOVI r3,102
  CMP r2,r3
  JMP[GT] @dnh_done
  MOVI r3,87
  SUB r2,r2,r3
dnh_digit:
  SHL r4,r4,4
  BOOL.14 r4,r4,r2
  ADD r8,r8,r13
  MOVI r3,8
  CMP r8,r3
  JMP[GE] @dnh_done
  ADD r1,r1,r13
  JMP @dnh_loop
dnh_done:
  ST r1,r0,@arg_ptr
  CMP r8,r0
  MOVI[NE] r2,1
  MOVI[EQ] r2,0
  ADD r1,r4,r0
  RET

dbg_setr:
  ST r15,r14,0
  ADD r14,r14,r13
  CALL @dbg_args_reset
  CALL @dbg_nexthex
  CMP r2,r0
  JMP[EQ] @dsr_bad
  MOVI r3,16
  CMP r1,r3
  JMP[GE] @dsr_bad
  ST r1,r0,@dsr_i
  CALL @dbg_nexthex
  CMP r2,r0
  JMP[EQ] @dsr_bad
  ST r1,r0,@dsr_v
  ST r14,r0,@dbg_sp
  LD r1,r0,@dsr_i
  LD r2,r0,@dsr_v
  CALL #DBG_REG_SET
  LD r14,r0,@dbg_sp
  ST r14,r0,@dbg_sp
  CALL #DBG_UINVAL
  LD r14,r0,@dbg_sp
  LD r1,r0,@dk_id
  MOVI r2,82
  CALL @vc_putc
  MOVI r1,82
  PUTC r1
  LD r1,r0,@dk_id
  LD r2,r0,@dsr_i
  MOVI r3,1
  CALL @dbg_puthex
  LD r1,r0,@dk_id
  MOVI r2,61
  CALL @vc_putc
  MOVI r1,61
  PUTC r1
  LD r1,r0,@dk_id
  LD r2,r0,@dsr_v
  MOVI r3,8
  CALL @dbg_puthex
  MOVI r1,10
  PUTC r1
  JMP @dsr_done
dsr_bad:
  LD r1,r0,@dk_id
  MOVI r2,@s_dbg_badarg
  CALL @vc_puts
dsr_done:
  SUB r14,r14,r13
  LD r15,r14,0
  RET
dsr_i:
.word 0
dsr_v:
.word 0

dbg_setm:
  ST r15,r14,0
  ADD r14,r14,r13
  CALL @dbg_args_reset
  CALL @dbg_nexthex
  CMP r2,r0
  JMP[EQ] @dsm_bad
  ST r1,r0,@dsm_a
  CALL @dbg_nexthex
  CMP r2,r0
  JMP[EQ] @dsm_bad
  ST r1,r0,@dsm_v
  ST r14,r0,@dbg_sp
  LD r1,r0,@dsm_a
  LD r2,r0,@dsm_v
  CALL #DBG_MEM_SET
  LD r14,r0,@dbg_sp
  ST r14,r0,@dbg_sp
  CALL #DBG_UINVAL
  LD r14,r0,@dbg_sp
  LD r1,r0,@dk_id
  MOVI r2,77
  CALL @vc_putc
  MOVI r1,77
  PUTC r1
  LD r1,r0,@dk_id
  LD r2,r0,@dsm_a
  MOVI r3,4
  CALL @dbg_puthex
  LD r1,r0,@dk_id
  MOVI r2,61
  CALL @vc_putc
  MOVI r1,61
  PUTC r1
  LD r1,r0,@dk_id
  LD r2,r0,@dsm_v
  MOVI r3,8
  CALL @dbg_puthex
  MOVI r1,10
  PUTC r1
  JMP @dsm_done
dsm_bad:
  LD r1,r0,@dk_id
  MOVI r2,@s_dbg_badarg
  CALL @vc_puts
dsm_done:
  SUB r14,r14,r13
  LD r15,r14,0
  RET
dsm_a:
.word 0
dsm_v:
.word 0

dbg_goto:
  ST r15,r14,0
  ADD r14,r14,r13
  CALL @dbg_args_reset
  CALL @dbg_nexthex
  CMP r2,r0
  JMP[EQ] @dgt_bad
  ST r1,r0,@dgt_pc
  ST r14,r0,@dbg_sp
  LD r1,r0,@dgt_pc
  CALL #DBG_PC_SET
  LD r14,r0,@dbg_sp
  ST r14,r0,@dbg_sp
  CALL #DBG_UINVAL
  LD r14,r0,@dbg_sp
  LD r1,r0,@dk_id
  MOVI r2,80
  CALL @vc_putc
  LD r1,r0,@dk_id
  MOVI r2,67
  CALL @vc_putc
  LD r1,r0,@dk_id
  MOVI r2,61
  CALL @vc_putc
  MOVI r1,80
  PUTC r1
  MOVI r1,67
  PUTC r1
  MOVI r1,61
  PUTC r1
  LD r1,r0,@dk_id
  LD r2,r0,@dgt_pc
  MOVI r3,4
  CALL @dbg_puthex
  MOVI r1,10
  PUTC r1
  JMP @dgt_done
dgt_bad:
  LD r1,r0,@dk_id
  MOVI r2,@s_dbg_badarg
  CALL @vc_puts
dgt_done:
  SUB r14,r14,r13
  LD r15,r14,0
  RET
dgt_pc:
.word 0
arg_ptr:
.word 0

; ---- undo one or more recorded scalar steps ----
; ---- typed word and class setters ----
dbg_setw:
ST r15,r14,0
ADD r14,r14,r13
CALL @dbg_args_reset
CALL @dbg_nexthex
CMP r2,r0
JMP[EQ] @dsw_bad
ST r1,r0,@dsw_a
CALL @dbg_nexthex
CMP r2,r0
JMP[EQ] @dsw_bad
ST r1,r0,@dsw_v
CALL @dbg_nexthex
CMP r2,r0
JMP[EQ] @dsw_bad
ST r1,r0,@dsw_c
MOVI r2,15
CMP r1,r2
JMP[GT] @dsw_bad
ST r14,r0,@dbg_sp
LD r1,r0,@dsw_a
CALL #DBG_MAP
LD r14,r0,@dbg_sp
ST r1,r0,@dsw_h
ST r14,r0,@dbg_sp
LD r1,r0,@dsw_h
LD r2,r0,@dsw_v
LD r3,r0,@dsw_c
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
ST r14,r0,@dbg_sp
CALL #DBG_UINVAL
LD r14,r0,@dbg_sp
ST r0,r0,@rd_rd
LD r1,r0,@dk_id
MOVI r2,87
CALL @vc_putc
MOVI r1,87
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@dsw_a
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,61
CALL @vc_putc
MOVI r1,61
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@dsw_v
MOVI r3,8
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,47
CALL @vc_putc
MOVI r1,47
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@dsw_c
MOVI r3,1
CALL @dbg_puthex
MOVI r1,10
PUTC r1
JMP @dsw_done
dsw_bad:
LD r1,r0,@dk_id
MOVI r2,@s_dbg_badarg
CALL @vc_puts
dsw_done:
SUB r14,r14,r13
LD r15,r14,0
RET
dsw_a:
.word 0
dsw_v:
.word 0
dsw_c:
.word 0
dsw_h:
.word 0

dbg_setc:
ST r15,r14,0
ADD r14,r14,r13
CALL @dbg_args_reset
CALL @dbg_nexthex
CMP r2,r0
JMP[EQ] @dsc_bad
ST r1,r0,@dsc_a
CALL @dbg_nexthex
CMP r2,r0
JMP[EQ] @dsc_bad
ST r1,r0,@dsc_c
MOVI r2,15
CMP r1,r2
JMP[GT] @dsc_bad
ST r14,r0,@dbg_sp
LD r1,r0,@dsc_a
CALL #DBG_MAP
LD r14,r0,@dbg_sp
ST r1,r0,@dsc_h
ST r14,r0,@dbg_sp
LD r1,r0,@dsc_h
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@dsc_v
ST r14,r0,@dbg_sp
LD r1,r0,@dsc_h
LD r2,r0,@dsc_v
LD r3,r0,@dsc_c
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
ST r14,r0,@dbg_sp
CALL #DBG_UINVAL
LD r14,r0,@dbg_sp
ST r0,r0,@rd_rd
LD r1,r0,@dk_id
MOVI r2,67
CALL @vc_putc
MOVI r1,67
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@dsc_a
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,61
CALL @vc_putc
MOVI r1,61
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@dsc_c
MOVI r3,1
CALL @dbg_puthex
MOVI r1,10
PUTC r1
JMP @dsc_done
dsc_bad:
LD r1,r0,@dk_id
MOVI r2,@s_dbg_badarg
CALL @vc_puts
dsc_done:
SUB r14,r14,r13
LD r15,r14,0
RET
dsc_a:
.word 0
dsc_c:
.word 0
dsc_h:
.word 0
dsc_v:
.word 0

; ---- desktop disassembly (8 words from PC or an address) ----
dbg_dis:
ST r15,r14,0
ADD r14,r14,r13
CALL @dbg_args_reset
CALL @dbg_nexthex
CMP r2,r0
JMP[EQ] @dg_pc
ST r1,r0,@dg_base
JMP @dg_start
dg_pc:
ST r14,r0,@dbg_sp
CALL #DBG_PC
LD r14,r0,@dbg_sp
ST r1,r0,@dg_base
dg_start:
MOVI r1,0
ST r1,r0,@dg_i
dg_loop:
LD r1,r0,@dg_i
MOVI r2,8
CMP r1,r2
JMP[GE] @dg_done
LD r1,r0,@dg_base
LD r2,r0,@dg_i
ADD r1,r1,r2
ST r1,r0,@dg_g
ST r14,r0,@dbg_sp
CALL #DBG_MAP
LD r14,r0,@dbg_sp
ST r1,r0,@dg_h
LD r1,r0,@dg_h
LD r2,r0,@dg_g
CALL @dis_word_at
LD r1,r0,@dg_i
ADD r1,r1,r13
ST r1,r0,@dg_i
JMP @dg_loop
dg_done:
SUB r14,r14,r13
LD r15,r14,0
RET
dg_base:
.word 0
dg_i:
.word 0
dg_g:
.word 0
dg_h:
.word 0

; route the shared disassembler to the debug window and COM1
dis_out:
ST r15,r0,@do_lnk
ST r1,r0,@do_1
ST r2,r0,@do_2
ST r3,r0,@do_3
ST r4,r0,@do_4
ST r5,r0,@do_5
ST r6,r0,@do_6
ST r7,r0,@do_7
ST r8,r0,@do_8
ST r11,r0,@do_11
ST r13,r0,@do_13
ST r9,r0,@do_c
LD r1,r0,@dk_id
LD r2,r0,@do_c
CALL @vc_putc
LD r9,r0,@do_c
PUTC r9
LD r1,r0,@do_1
LD r2,r0,@do_2
LD r3,r0,@do_3
LD r4,r0,@do_4
LD r5,r0,@do_5
LD r6,r0,@do_6
LD r7,r0,@do_7
LD r8,r0,@do_8
LD r11,r0,@do_11
LD r13,r0,@do_13
LD r15,r0,@do_lnk
RET
do_1:
.word 0
do_2:
.word 0
do_3:
.word 0
do_4:
.word 0
do_5:
.word 0
do_6:
.word 0
do_7:
.word 0
do_8:
.word 0
do_11:
.word 0
do_13:
.word 0
do_c:
.word 0
do_lnk:
.word 0

; ---- checkpoint: registers + the 64K cart arena ----
dbg_checkpoint:
ST r15,r14,0
ADD r14,r14,r13
LA r1,0x90000
ST r1,r0,@ck_hdr
MOVI r1,0
ST r1,r0,@ck_i
ck_sl:
LD r4,r0,@ck_i
MOVI r5,16
CMP r4,r5
JMP[GE] @ck_sg
ST r14,r0,@dbg_sp
LD r1,r0,@ck_i
CALL #DBG_REG
LD r14,r0,@dbg_sp
ST r1,r0,@ck_v
LD r1,r0,@ck_hdr
LD r2,r0,@ck_i
ADD r1,r1,r2
LD r2,r0,@ck_v
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r1,r0,@ck_i
ADD r1,r1,r13
ST r1,r0,@ck_i
JMP @ck_sl
ck_sg:
ST r14,r0,@dbg_sp
CALL #DBG_PC
LD r14,r0,@dbg_sp
ST r1,r0,@ck_pc
LD r1,r0,@ck_hdr
ADDI r1,r1,16
LD r2,r0,@ck_pc
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
ST r14,r0,@dbg_sp
CALL #DBG_STATE_GET
LD r14,r0,@dbg_sp
ST r1,r0,@ck_k
ST r2,r0,@ck_cd
LD r1,r0,@ck_hdr
ADDI r1,r1,17
LD r2,r0,@ck_k
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r1,r0,@ck_hdr
ADDI r1,r1,18
LD r2,r0,@ck_cd
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r1,r0,@ck_hdr
ADDI r1,r1,19
MOVI r2,0xC4EC
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
ST r14,r0,@dbg_sp
CALL #DBG_CKPT_TO
LD r14,r0,@dbg_sp
MOVI r1,67
PUTC r1
MOVI r1,75
PUTC r1
MOVI r1,80
PUTC r1
MOVI r1,84
PUTC r1
MOVI r1,61
PUTC r1
MOVI r1,49
PUTC r1
MOVI r1,10
PUTC r1
SUB r14,r14,r13
LD r15,r14,0
RET

dbg_restore:
ST r15,r14,0
ADD r14,r14,r13
LA r1,0x90000
ST r1,r0,@ck_hdr
ADDI r1,r1,19
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
MOVI r2,0xC4EC
CMP r1,r2
JMP[NE] @ckr_bad
MOVI r1,0
ST r1,r0,@ck_i
ckr_rl:
LD r4,r0,@ck_i
MOVI r5,16
CMP r4,r5
JMP[GE] @ckr_rg
LD r1,r0,@ck_hdr
ADD r1,r1,r4
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@ck_v
LD r1,r0,@ck_i
LD r2,r0,@ck_v
ST r14,r0,@dbg_sp
CALL #DBG_REG_SET
LD r14,r0,@dbg_sp
LD r1,r0,@ck_i
ADD r1,r1,r13
ST r1,r0,@ck_i
JMP @ckr_rl
ckr_rg:
LD r1,r0,@ck_hdr
ADDI r1,r1,16
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@ck_pc
LD r1,r0,@ck_pc
ST r14,r0,@dbg_sp
CALL #DBG_PC_SET
LD r14,r0,@dbg_sp
LD r1,r0,@ck_hdr
ADDI r1,r1,17
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@ck_k
LD r1,r0,@ck_hdr
ADDI r1,r1,18
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@ck_cd
LD r1,r0,@ck_k
LD r2,r0,@ck_cd
ST r14,r0,@dbg_sp
CALL #DBG_STATE_SET
LD r14,r0,@dbg_sp
ST r14,r0,@dbg_sp
CALL #DBG_CKPT_FROM
LD r14,r0,@dbg_sp
ST r14,r0,@dbg_sp
CALL #DBG_UINVAL
LD r14,r0,@dbg_sp
ST r0,r0,@rd_rd
MOVI r1,80
PUTC r1
MOVI r1,67
PUTC r1
MOVI r1,61
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@ck_pc
MOVI r3,4
CALL @dbg_puthex
MOVI r1,10
PUTC r1
JMP @ckr_done
ckr_bad:
LD r1,r0,@dk_id
MOVI r2,@s_dbg_nockpt
CALL @vc_puts
MOVI r1,78
PUTC r1
MOVI r1,79
PUTC r1
MOVI r1,67
PUTC r1
MOVI r1,75
PUTC r1
MOVI r1,80
PUTC r1
MOVI r1,84
PUTC r1
MOVI r1,10
PUTC r1
ckr_done:
SUB r14,r14,r13
LD r15,r14,0
RET

dbg_ckpt_clear:
ST r15,r0,@ck_lnk
LA r1,0x90000
ADDI r1,r1,19
MOVI r2,0
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r15,r0,@ck_lnk
RET

ck_hdr:
.word 0
ck_i:
.word 0
ck_v:
.word 0
ck_pc:
.word 0
ck_k:
.word 0
ck_cd:
.word 0
ck_lnk:
.word 0

; ---- redo recording: save the post-step state before undo restores it ----
dbg_redo_save:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@rd_ri
SHL r1,r1,5
LA r2,0x62000
ADD r1,r1,r2
ST r1,r0,@rd_slot
MOVI r1,0
ST r1,r0,@rd_i
drs_rl:
LD r4,r0,@rd_i
MOVI r5,16
CMP r4,r5
JMP[GE] @drs_rg
ST r14,r0,@dbg_sp
LD r1,r0,@rd_i
CALL #DBG_REG
LD r14,r0,@dbg_sp
ST r1,r0,@rd_v
LD r1,r0,@rd_slot
LD r2,r0,@rd_i
ADD r1,r1,r2
LD r2,r0,@rd_v
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r1,r0,@rd_i
ADD r1,r1,r13
ST r1,r0,@rd_i
JMP @drs_rl
drs_rg:
ST r14,r0,@dbg_sp
CALL #DBG_PC
LD r14,r0,@dbg_sp
ST r1,r0,@rd_pc
LD r1,r0,@rd_slot
ADDI r1,r1,16
LD r2,r0,@rd_pc
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
ST r14,r0,@dbg_sp
CALL #DBG_STATE_GET
LD r14,r0,@dbg_sp
ST r1,r0,@rd_k
ST r2,r0,@rd_cd
LD r1,r0,@rd_slot
ADDI r1,r1,17
LD r2,r0,@rd_k
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r1,r0,@rd_slot
ADDI r1,r1,18
LD r2,r0,@rd_cd
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r1,r0,@du_slot
ADDI r1,r1,20
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@rd_nw
LD r1,r0,@rd_slot
ADDI r1,r1,19
LD r2,r0,@rd_nw
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
MOVI r1,0
ST r1,r0,@rd_i
drs_wl:
LD r4,r0,@rd_i
LD r5,r0,@rd_nw
CMP r4,r5
JMP[GE] @drs_wd
MOVI r6,3
MUL r6,r4,r6
ADDI r6,r6,21
LD r1,r0,@du_slot
ADD r1,r1,r6
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@rd_ha
LD r1,r0,@rd_ha
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@rd_v
LD r1,r0,@rd_ha
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH_CLS
LD r14,r0,@dbg_sp
ST r1,r0,@rd_c
LD r4,r0,@rd_i
MOVI r6,3
MUL r6,r4,r6
ADDI r6,r6,20
LD r1,r0,@rd_slot
ADD r1,r1,r6
ST r1,r0,@rd_ep
LD r1,r0,@rd_ep
LD r2,r0,@rd_ha
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r1,r0,@rd_ep
ADDI r1,r1,1
LD r2,r0,@rd_v
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r1,r0,@rd_ep
ADDI r1,r1,2
LD r2,r0,@rd_c
MOVI r3,0
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r1,r0,@rd_i
ADD r1,r1,r13
ST r1,r0,@rd_i
JMP @drs_wl
drs_wd:
LD r1,r0,@rd_ri
ADD r1,r1,r13
MOVI r2,31
BOOL.8 r1,r1,r2
ST r1,r0,@rd_ri
LD r1,r0,@rd_rd
MOVI r2,32
CMP r1,r2
JMP[GE] @drs_end
ADD r1,r1,r13
ST r1,r0,@rd_rd
drs_end:
SUB r14,r14,r13
LD r15,r14,0
RET

dbg_undo:
ST r15,r14,0
ADD r14,r14,r13
CALL @dbg_args_reset
CALL @dbg_nexthex
CMP r2,r0
JMP[EQ] @du_one
ST r1,r0,@du_n
CMP r1,r0
JMP[NE] @du_go
du_one:
MOVI r1,1
ST r1,r0,@du_n
du_go:
CALL @dbg_undo_one
LD r1,r0,@du_ok
CMP r1,r0
JMP[EQ] @du_wdone
LD r1,r0,@du_n
SUB r1,r1,r13
ST r1,r0,@du_n
CMP r1,r0
JMP[GT] @du_go
du_wdone:
SUB r14,r14,r13
LD r15,r14,0
RET

dbg_undo_one:
ST r15,r14,0
ADD r14,r14,r13
ST r14,r0,@dbg_sp
CALL #DBG_USNAP
LD r14,r0,@dbg_sp
ST r1,r0,@du_idx
ST r2,r0,@du_dep
LA r1,0x30000
ST r1,r0,@du_base
LD r3,r0,@du_dep
CMP r3,r0
JMP[EQ] @du_none
LD r1,r0,@du_idx
SUB r1,r1,r13
MOVI r2,31
BOOL.8 r1,r1,r2
SHL r1,r1,5
LD r2,r0,@du_base
ADD r1,r1,r2
ST r1,r0,@du_slot
CALL @dbg_redo_save
MOVI r1,0
ST r1,r0,@du_i
du_rl:
LD r4,r0,@du_i
MOVI r5,16
CMP r4,r5
JMP[GE] @du_rg_done
LD r1,r0,@du_slot
ADD r1,r1,r4
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@du_v
LD r1,r0,@du_i
LD r2,r0,@du_v
ST r14,r0,@dbg_sp
CALL #DBG_REG_SET
LD r14,r0,@dbg_sp
LD r1,r0,@du_i
ADD r1,r1,r13
ST r1,r0,@du_i
JMP @du_rl
du_rg_done:
LD r1,r0,@du_slot
ADDI r1,r1,16
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@du_pc
LD r1,r0,@du_pc
ST r14,r0,@dbg_sp
CALL #DBG_PC_SET
LD r14,r0,@dbg_sp
LD r1,r0,@du_slot
ADDI r1,r1,17
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@du_k
LD r1,r0,@du_slot
ADDI r1,r1,18
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@du_cd
LD r1,r0,@du_k
LD r2,r0,@du_cd
ST r14,r0,@dbg_sp
CALL #DBG_STATE_SET
LD r14,r0,@dbg_sp
LD r1,r0,@du_slot
ADDI r1,r1,20
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@du_nw
MOVI r1,0
ST r1,r0,@du_i
du_wl:
LD r4,r0,@du_i
LD r5,r0,@du_nw
CMP r4,r5
JMP[GE] @du_wdone
MOVI r6,3
MUL r6,r4,r6
ADDI r6,r6,21
LD r1,r0,@du_slot
ADD r1,r1,r6
ST r1,r0,@du_ep
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@du_ha
LD r1,r0,@du_ep
ADDI r1,r1,1
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@du_v
LD r1,r0,@du_ep
ADDI r1,r1,2
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@du_c
LD r1,r0,@du_ha
LD r2,r0,@du_v
LD r3,r0,@du_c
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r1,r0,@du_i
ADD r1,r1,r13
ST r1,r0,@du_i
JMP @du_wl
du_wdone:
ST r14,r0,@dbg_sp
CALL #DBG_UDONE
LD r14,r0,@dbg_sp
MOVI r1,1
ST r1,r0,@du_ok
MOVI r1,80
PUTC r1
MOVI r1,67
PUTC r1
MOVI r1,61
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@du_pc
MOVI r3,4
CALL @dbg_puthex
MOVI r1,10
PUTC r1
JMP @du_done
du_none:
ST r0,r0,@du_ok
LD r1,r0,@dk_id
MOVI r2,@s_dbg_noundo
CALL @vc_puts
MOVI r1,78
PUTC r1
MOVI r1,79
PUTC r1
MOVI r1,85
PUTC r1
MOVI r1,78
PUTC r1
MOVI r1,68
PUTC r1
MOVI r1,79
PUTC r1
MOVI r1,10
PUTC r1
du_done:
LD r14,r0,@dbg_sp
SUB r14,r14,r13
LD r15,r14,0
RET
; ---- redo one or more saved post-step states ----
dbg_redo:
ST r15,r14,0
ADD r14,r14,r13
CALL @dbg_args_reset
CALL @dbg_nexthex
CMP r2,r0
JMP[EQ] @ddr_one
ST r1,r0,@rd_cnt
CMP r1,r0
JMP[NE] @ddr_start
ddr_one:
MOVI r1,1
ST r1,r0,@rd_cnt
ddr_start:
LD r1,r0,@rd_rd
CMP r1,r0
JMP[EQ] @ddr_none
ddr_loop:
LD r1,r0,@rd_ri
SUB r1,r1,r13
MOVI r2,31
BOOL.8 r1,r1,r2
SHL r1,r1,5
LA r2,0x62000
ADD r1,r1,r2
ST r1,r0,@rd_slot
MOVI r1,0
ST r1,r0,@rd_i
ddr_rl:
LD r4,r0,@rd_i
MOVI r5,16
CMP r4,r5
JMP[GE] @ddr_rg
LD r1,r0,@rd_slot
ADD r1,r1,r4
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@rd_v
LD r1,r0,@rd_i
LD r2,r0,@rd_v
ST r14,r0,@dbg_sp
CALL #DBG_REG_SET
LD r14,r0,@dbg_sp
LD r1,r0,@rd_i
ADD r1,r1,r13
ST r1,r0,@rd_i
JMP @ddr_rl
ddr_rg:
LD r1,r0,@rd_slot
ADDI r1,r1,16
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@rd_pc
LD r1,r0,@rd_pc
ST r14,r0,@dbg_sp
CALL #DBG_PC_SET
LD r14,r0,@dbg_sp
LD r1,r0,@rd_slot
ADDI r1,r1,17
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@rd_k
LD r1,r0,@rd_slot
ADDI r1,r1,18
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@rd_cd
LD r1,r0,@rd_k
LD r2,r0,@rd_cd
ST r14,r0,@dbg_sp
CALL #DBG_STATE_SET
LD r14,r0,@dbg_sp
LD r1,r0,@rd_slot
ADDI r1,r1,19
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@rd_nw
MOVI r1,0
ST r1,r0,@rd_i
ddr_wl:
LD r4,r0,@rd_i
LD r5,r0,@rd_nw
CMP r4,r5
JMP[GE] @ddr_wd
MOVI r6,3
MUL r6,r4,r6
ADDI r6,r6,20
LD r1,r0,@rd_slot
ADD r1,r1,r6
ST r1,r0,@rd_ep
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@rd_ha
LD r1,r0,@rd_ep
ADDI r1,r1,1
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@rd_v
LD r1,r0,@rd_ep
ADDI r1,r1,2
ST r14,r0,@dbg_sp
CALL #DBG_MEM_GETH
LD r14,r0,@dbg_sp
ST r1,r0,@rd_c
LD r1,r0,@rd_ha
LD r2,r0,@rd_v
LD r3,r0,@rd_c
ST r14,r0,@dbg_sp
CALL #DBG_MEM_SETH
LD r14,r0,@dbg_sp
LD r1,r0,@rd_i
ADD r1,r1,r13
ST r1,r0,@rd_i
JMP @ddr_wl
ddr_wd:
ST r14,r0,@dbg_sp
CALL #DBG_UPOP
LD r14,r0,@dbg_sp
LD r1,r0,@rd_ri
SUB r1,r1,r13
MOVI r2,31
BOOL.8 r1,r1,r2
ST r1,r0,@rd_ri
LD r1,r0,@rd_rd
SUB r1,r1,r13
ST r1,r0,@rd_rd
MOVI r1,80
PUTC r1
MOVI r1,67
PUTC r1
MOVI r1,61
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@rd_pc
MOVI r3,4
CALL @dbg_puthex
MOVI r1,10
PUTC r1
LD r1,r0,@rd_cnt
SUB r1,r1,r13
ST r1,r0,@rd_cnt
CMP r1,r0
JMP[EQ] @ddr_end
LD r1,r0,@rd_rd
CMP r1,r0
JMP[GT] @ddr_loop
JMP @ddr_end
ddr_none:
LD r1,r0,@dk_id
MOVI r2,@s_dbg_noredo
CALL @vc_puts
MOVI r1,78
PUTC r1
MOVI r1,79
PUTC r1
MOVI r1,82
PUTC r1
MOVI r1,69
PUTC r1
MOVI r1,68
PUTC r1
MOVI r1,79
PUTC r1
MOVI r1,10
PUTC r1
ddr_end:
SUB r14,r14,r13
LD r15,r14,0
RET

rd_ri:
.word 0
rd_rd:
.word 0
rd_slot:
.word 0
rd_i:
.word 0
rd_v:
.word 0
rd_ha:
.word 0
rd_pc:
.word 0
rd_k:
.word 0
rd_cd:
.word 0
rd_nw:
.word 0
rd_ep:
.word 0
rd_c:
.word 0
rd_cnt:
.word 0


du_base:
.word 0
du_ok:
.word 0
du_n:
.word 0
du_idx:
.word 0
du_dep:
.word 0
du_slot:
.word 0
du_i:
.word 0
du_v:
.word 0
du_ha:
.word 0
du_pc:
.word 0
du_k:
.word 0
du_cd:
.word 0
du_nw:
.word 0
du_ep:
.word 0
du_c:
.word 0

; ---- bp <hex> / wp <hex>: toggle a table entry ----
dbg_bp_arg:
ST r15,r14,0
ADD r14,r14,r13
CALL @dbg_args_reset
CALL @dbg_nexthex
CMP r2,r0
JMP[EQ] @dbpa_bad
ST r1,r0,@dbpa_v
ST r14,r0,@dbg_sp
LD r1,r0,@dbpa_v
CALL #DBG_BP_TOGGLE
LD r14,r0,@dbg_sp
ST r1,r0,@dbpa_r
LD r1,r0,@dk_id
MOVI r2,@s_dbg_bpcmd
CALL @vc_puts
MOVI r1,66
PUTC r1
MOVI r1,80
PUTC r1
MOVI r1,61
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@dbpa_v
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
LD r2,r0,@dbpa_r
CMP r2,r0
MOVI r2,@s_dbg_off
MOVI[NE] r2,@s_dbg_on
CALL @vc_puts
MOVI r1,10
PUTC r1
JMP @dbpa_done
dbpa_bad:
LD r1,r0,@dk_id
MOVI r2,@s_dbg_badarg
CALL @vc_puts
dbpa_done:
SUB r14,r14,r13
LD r15,r14,0
RET
dbpa_v:
.word 0
dbpa_r:
.word 0

dbg_wp_arg:
ST r15,r14,0
ADD r14,r14,r13
CALL @dbg_args_reset
CALL @dbg_nexthex
CMP r2,r0
JMP[EQ] @dwpa_bad
ST r1,r0,@dwpa_v
ST r14,r0,@dbg_sp
LD r1,r0,@dwpa_v
CALL #DBG_WP_TOGGLE
LD r14,r0,@dbg_sp
ST r1,r0,@dwpa_r
LD r1,r0,@dk_id
MOVI r2,@s_dbg_w
CALL @vc_puts
MOVI r1,87
PUTC r1
MOVI r1,61
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@dwpa_v
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
LD r2,r0,@dwpa_r
CMP r2,r0
MOVI r2,@s_dbg_off
MOVI[NE] r2,@s_dbg_on
CALL @vc_puts
MOVI r1,10
PUTC r1
JMP @dwpa_done
dwpa_bad:
LD r1,r0,@dk_id
MOVI r2,@s_dbg_badarg
CALL @vc_puts
dwpa_done:
SUB r14,r14,r13
LD r15,r14,0
RET
dwpa_v:
.word 0
dwpa_r:
.word 0

; ---- breakpoint/watchpoint lists ----
dbg_bps:
ST r15,r14,0
ADD r14,r14,r13
ST r14,r0,@dbg_sp
CALL #DBG_BP_LIST
LD r14,r0,@dbg_sp
ST r1,r0,@bp_ptr
ST r2,r0,@bp_n
LD r1,r0,@dk_id
MOVI r2,@s_dbg_bp
CALL @vc_puts
LD r1,r0,@dk_id
LD r2,r0,@bp_n
MOVI r3,1
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,58
CALL @vc_putc
MOVI r1,58
PUTC r1
MOVI r3,0
ST r3,r0,@bp_i
bp_loop:
LD r3,r0,@bp_i
LD r2,r0,@bp_n
CMP r3,r2
JMP[GE] @bp_done
CMP r3,r0
JMP[EQ] @bp_nospace
MOVI r1,32
PUTC r1
bp_nospace:
LD r1,r0,@bp_ptr
ADD r1,r1,r3
LD r2,r1,0
LD r1,r0,@dk_id
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,32
CALL @vc_putc
LD r1,r0,@bp_i
ADD r1,r1,r13
ST r1,r0,@bp_i
JMP @bp_loop
bp_done:
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
MOVI r1,10
PUTC r1
SUB r14,r14,r13
LD r15,r14,0
RET
bp_ptr:
.word 0
bp_n:
.word 0
bp_i:
.word 0

dbg_wps:
ST r15,r14,0
ADD r14,r14,r13
ST r14,r0,@dbg_sp
CALL #DBG_WP_LIST
LD r14,r0,@dbg_sp
ST r1,r0,@wp_ptr
ST r2,r0,@wp_n
LD r1,r0,@dk_id
MOVI r2,@s_dbg_w
CALL @vc_puts
LD r1,r0,@dk_id
LD r2,r0,@wp_n
MOVI r3,1
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,58
CALL @vc_putc
MOVI r1,58
PUTC r1
MOVI r3,0
ST r3,r0,@wp_i
wp_loop:
LD r3,r0,@wp_i
LD r2,r0,@wp_n
CMP r3,r2
JMP[GE] @wp_done
CMP r3,r0
JMP[EQ] @wp_nospace
MOVI r1,32
PUTC r1
wp_nospace:
LD r1,r0,@wp_ptr
ADD r1,r1,r3
LD r2,r1,0
LD r1,r0,@dk_id
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,32
CALL @vc_putc
LD r1,r0,@wp_i
ADD r1,r1,r13
ST r1,r0,@wp_i
JMP @wp_loop
wp_done:
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
MOVI r1,10
PUTC r1
SUB r14,r14,r13
LD r15,r14,0
RET
wp_ptr:
.word 0
wp_n:
.word 0
wp_i:
.word 0

; ---- memory words at PC, with classes ----
dbg_mem:
ST r15,r14,0
ADD r14,r14,r13
CALL @dbg_args_reset
CALL @dbg_nexthex
CMP r2,r0
JMP[EQ] @dm_pc
ST r1,r0,@dm_base
JMP @dm_start
dm_pc:
ST r14,r0,@dbg_sp
CALL #DBG_PC
LD r14,r0,@dbg_sp
ST r1,r0,@dm_base
dm_start:
MOVI r1,0
ST r1,r0,@dm_i
dm_loop:
LD r1,r0,@dm_base
LD r2,r0,@dm_i
ADD r1,r1,r2
ST r1,r0,@dm_addr
ST r14,r0,@dbg_sp
LD r1,r0,@dm_addr
CALL #DBG_MEM
LD r14,r0,@dbg_sp
ST r1,r0,@dm_val
ST r14,r0,@dbg_sp
LD r1,r0,@dm_addr
CALL #DBG_MEM_CLS
LD r14,r0,@dbg_sp
ST r1,r0,@dm_cls
MOVI r1,77
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@dm_addr
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,58
CALL @vc_putc
LD r1,r0,@dk_id
LD r2,r0,@dm_val
MOVI r3,8
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,32
CALL @vc_putc
LD r1,r0,@dk_id
LD r2,r0,@dm_cls
MOVI r3,1
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
MOVI r1,10
PUTC r1
LD r1,r0,@dm_i
ADD r1,r1,r13
ST r1,r0,@dm_i
MOVI r2,8
CMP r1,r2
JMP[LT] @dm_loop
SUB r14,r14,r13
LD r15,r14,0
RET
dm_base:
.word 0
dm_i:
.word 0
dm_addr:
.word 0
dm_val:
.word 0
dm_cls:
.word 0

; ---- last four diagnostic records ----
dbg_log:
ST r15,r14,0
ADD r14,r14,r13
ST r14,r0,@dbg_sp
CALL #DBG_LOG
LD r14,r0,@dbg_sp
ST r1,r0,@lg_ptr
ST r2,r0,@lg_i
CMP r2,r0
JMP[NE] @lg_have
LD r1,r0,@dk_id
MOVI r2,@s_dbg_nolog
CALL @vc_puts
JMP @lg_done
lg_have:
ADD r3,r2,r0
MOVI r4,4
CMP r3,r4
JMP[LE] @lg_cnt
ADD r3,r4,r0
lg_cnt:
ST r3,r0,@lg_n
SUB r3,r2,r3
MOVI r4,255
BOOL.8 r3,r3,r4
ST r3,r0,@lg_s
lg_loop:
LD r2,r0,@lg_s
SHL r2,r2,3
LD r1,r0,@lg_ptr
ADD r1,r1,r2
LDN r3,r1,0
ST r3,r0,@lg_t
LD r3,r1,0
SHR r3,r3,24
ST r3,r0,@lg_c
LD r3,r1,1
LA r4,0xFFFFFF
BOOL.8 r3,r3,r4
ST r3,r0,@lg_site
MOVI r1,68
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@lg_t
MOVI r3,1
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,58
CALL @vc_putc
LD r1,r0,@dk_id
LD r2,r0,@lg_c
MOVI r3,2
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,58
CALL @vc_putc
LD r1,r0,@dk_id
LD r2,r0,@lg_site
MOVI r3,6
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
MOVI r1,10
PUTC r1
LD r1,r0,@lg_s
ADD r1,r1,r13
MOVI r2,255
BOOL.8 r1,r1,r2
ST r1,r0,@lg_s
LD r1,r0,@lg_n
SUB r1,r1,r13
ST r1,r0,@lg_n
CMP r1,r0
JMP[NE] @lg_loop
lg_done:
SUB r14,r14,r13
LD r15,r14,0
RET
lg_ptr:
.word 0
lg_i:
.word 0
lg_s:
.word 0
lg_n:
.word 0
lg_t:
.word 0
lg_c:
.word 0
lg_site:
.word 0

; ---- carts: list visible TOC entries ----
dbg_carts:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@dk_id
MOVI r2,@s_dbg_carts
CALL @vc_puts
LA r1,#TOC_SNAP
ST r1,r0,@dc_ptr
MOVI r1,0
ST r1,r0,@dc_n
dc_loop:
LD r8,r0,@dc_ptr
LD r1,r8,0
CMP r1,r0
JMP[EQ] @dc_done
LD r2,r8,7
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @dc_skip
LD r1,r8,0
ST r1,r0,@dc_id
LD r1,r0,@dk_id
LD r2,r0,@dc_id
MOVI r3,1
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,32
CALL @vc_putc
LD r2,r8,3
LD r1,r0,@dk_id
CALL @vc_puts
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
MOVI r1,10
PUTC r1
dc_skip:
LD r1,r0,@dc_ptr
ADDI r1,r1,16
ST r1,r0,@dc_ptr
LD r1,r0,@dc_n
ADD r1,r1,r13
ST r1,r0,@dc_n
MOVI r2,87
CMP r1,r2
JMP[LT] @dc_loop
dc_done:
SUB r14,r14,r13
LD r15,r14,0
RET
dc_ptr:
.word 0
dc_n:
.word 0
dc_id:
.word 0

; ---- load <catalog id>: copy the sealed payload to the debug arena ----
dbg_load:
ST r15,r14,0
ADD r14,r14,r13
CALL @dbg_argnum
CMP r2,r0
JMP[EQ] @dl_argbad
ST r1,r0,@dl_id
LA r1,#TOC_SNAP
ST r1,r0,@dl_ptr
dl_loop:
LD r8,r0,@dl_ptr
LD r1,r8,0
CMP r1,r0
JMP[EQ] @dl_bad
LD r2,r8,7
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @dl_skip
LD r2,r0,@dl_id
CMP r1,r2
JMP[EQ] @dl_found
dl_skip:
LD r1,r0,@dl_ptr
ADDI r1,r1,16
ST r1,r0,@dl_ptr
JMP @dl_loop
dl_found:
ST r14,r0,@dbg_sp
LD r1,r0,@dl_ptr
CALL #DBG_CART
LD r14,r0,@dbg_sp
ST r1,r0,@dl_rc
LD r1,r0,@dl_rc
CMP r1,r0
JMP[EQ] @dl_bad
LD r1,r0,@dk_id
MOVI r2,@s_dbg_loaded
CALL @vc_puts
CALL @dbg_show_state
JMP @dl_done
dl_argbad:
dl_bad:
LD r1,r0,@dk_id
MOVI r2,@s_dbg_nocart
CALL @vc_puts
dl_done:
SUB r14,r14,r13
LD r15,r14,0
RET
dl_ptr:
.word 0
dl_id:
.word 0
dl_rc:
.word 0

; r1=value, r2=1 valid; parses the first decimal argument after the command
dbg_argnum:
ST r15,r14,0
ADD r14,r14,r13
LA r1,#FNB
da_skip:
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @da_bad
MOVI r3,32
CMP r2,r3
JMP[EQ] @da_sp
ADD r1,r1,r13
JMP @da_skip
da_sp:
ADD r1,r1,r13
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @da_bad
MOVI r3,32
CMP r2,r3
JMP[EQ] @da_sp
MOVI r4,0
MOVI r5,0
da_digit:
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @da_done_cart
MOVI r3,48
CMP r2,r3
JMP[LT] @da_done_cart
MOVI r3,57
CMP r2,r3
JMP[GT] @da_done_cart
MOVI r3,48
SUB r2,r2,r3
MOVI r3,10
MUL r4,r4,r3
ADD r4,r4,r2
MOVI r5,1
ADD r1,r1,r13
JMP @da_digit
da_done_cart:
ADD r1,r4,r0
ADD r2,r5,r0
SUB r14,r14,r13
LD r15,r14,0
RET
da_bad:
MOVI r1,0
MOVI r2,0
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- registers, four per row ----
dbg_regs:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,0
ST r1,r0,@dr_i
dr_loop:
LD r1,r0,@dk_id
MOVI r2,82
CALL @vc_putc
MOVI r1,82
PUTC r1
LD r1,r0,@dk_id
LD r2,r0,@dr_i
MOVI r3,1
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,61
CALL @vc_putc
MOVI r1,61
PUTC r1
ST r14,r0,@dbg_sp
LD r1,r0,@dr_i
CALL #DBG_REG
LD r14,r0,@dbg_sp
ST r1,r0,@dr_v
LD r1,r0,@dk_id
LD r2,r0,@dr_v
MOVI r3,8
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,32
CALL @vc_putc
LD r1,r0,@dr_i
ADD r1,r1,r13
ST r1,r0,@dr_i
MOVI r2,3
BOOL.8 r3,r1,r2
CMP r3,r0
JMP[NE] @dr_next
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
MOVI r1,10
PUTC r1
dr_next:
LD r1,r0,@dr_i
MOVI r2,16
CMP r1,r2
JMP[LT] @dr_loop
SUB r14,r14,r13
LD r15,r14,0
RET
dr_i:
.word 0
dr_v:
.word 0

; ---- last eight fetches ----
dbg_hist:
ST r15,r14,0
ADD r14,r14,r13
ST r14,r0,@dbg_sp
CALL #DBG_HIST
LD r14,r0,@dbg_sp
ST r1,r0,@dh_ptr
ST r2,r0,@dh_hi
LD r1,r0,@dk_id
MOVI r2,@s_dbg_histp
CALL @vc_puts
LD r3,r0,@dh_hi
MOVI r4,8
SUB r3,r3,r4
MOVI r4,4095
BOOL.8 r3,r3,r4
ST r3,r0,@dh_s
MOVI r1,0
ST r1,r0,@dh_n
dh_loop:
LD r3,r0,@dh_s
LD r1,r0,@dh_ptr
ADD r1,r1,r3
LD r2,r1,0
MOVI r4,0xFFFF
BOOL.8 r2,r2,r4
LD r1,r0,@dk_id
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,32
CALL @vc_putc
LD r1,r0,@dh_s
ADD r1,r1,r13
MOVI r2,4095
BOOL.8 r1,r1,r2
ST r1,r0,@dh_s
LD r1,r0,@dh_n
ADD r1,r1,r13
ST r1,r0,@dh_n
MOVI r2,8
CMP r1,r2
JMP[LT] @dh_loop
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
SUB r14,r14,r13
LD r15,r14,0
RET
dh_ptr:
.word 0
dh_hi:
.word 0
dh_s:
.word 0
dh_n:
.word 0

; ---- shadow call stack, newest first, at most eight ----
dbg_stack:
ST r15,r14,0
ADD r14,r14,r13
ST r14,r0,@dbg_sp
CALL #DBG_STACK
LD r14,r0,@dbg_sp
ST r1,r0,@dst_ptr
ST r2,r0,@dst_d
LD r1,r0,@dk_id
MOVI r2,@s_dbg_stackp
CALL @vc_puts
LD r1,r0,@dk_id
LD r2,r0,@dst_d
MOVI r3,1
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,58
CALL @vc_putc
LD r1,r0,@dk_id
MOVI r2,32
CALL @vc_putc
LD r1,r0,@dst_d
CMP r1,r0
JMP[EQ] @dst_empty
MOVI r2,8
CMP r1,r2
JMP[LE] @dst_n
ADD r1,r2,r0
dst_n:
ST r1,r0,@dst_cnt
dst_loop:
LD r1,r0,@dst_d
SUB r1,r1,r13
ST r1,r0,@dst_d
LD r2,r0,@dst_ptr
ADD r2,r2,r1
LD r2,r2,0
LD r1,r0,@dk_id
MOVI r3,4
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,32
CALL @vc_putc
LD r1,r0,@dst_cnt
SUB r1,r1,r13
ST r1,r0,@dst_cnt
CMP r1,r0
JMP[NE] @dst_loop
JMP @dst_nl
dst_empty:
LD r1,r0,@dk_id
MOVI r2,@s_dbg_empty
CALL @vc_puts
JMP @dst_done
dst_nl:
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
dst_done:
SUB r14,r14,r13
LD r15,r14,0
RET
dst_ptr:
.word 0
dst_d:
.word 0
dst_cnt:
.word 0

; ---- live 4x4 type matrix ----
dbg_types:
ST r15,r14,0
ADD r14,r14,r13
ST r14,r0,@dbg_sp
CALL #DBG_COUNTS
LD r14,r0,@dbg_sp
ST r1,r0,@dt_ptr
MOVI r1,0
ST r1,r0,@dt_i
MOVI r1,0
ST r1,r0,@dt_col
dt_row:
LD r1,r0,@dk_id
MOVI r2,@s_dbg_typesp
CALL @vc_puts
MOVI r1,0
ST r1,r0,@dt_col
dt_col_loop:
LD r3,r0,@dt_i
MOVI r2,@dbg_tnames
ADD r2,r2,r3
LD r2,r2,0
LD r1,r0,@dk_id
CALL @vc_puts
LD r1,r0,@dk_id
MOVI r2,58
CALL @vc_putc
LD r3,r0,@dt_i
LD r2,r0,@dt_ptr
ADD r2,r2,r3
LD r2,r2,0
LD r1,r0,@dk_id
MOVI r3,2
CALL @dbg_puthex
LD r1,r0,@dk_id
MOVI r2,32
CALL @vc_putc
LD r1,r0,@dt_i
ADD r1,r1,r13
ST r1,r0,@dt_i
LD r1,r0,@dt_col
ADD r1,r1,r13
ST r1,r0,@dt_col
MOVI r2,4
CMP r1,r2
JMP[LT] @dt_col_loop
LD r1,r0,@dk_id
MOVI r2,10
CALL @vc_putc
LD r1,r0,@dt_i
MOVI r2,16
CMP r1,r2
JMP[LT] @dt_row
SUB r14,r14,r13
LD r15,r14,0
RET
dt_ptr:
.word 0
dt_i:
.word 0
dt_col:
.word 0

; debug strings and the 16 type tags
s_dbg_banner:
.str "\nNANDBG DEBUG CLI\ncarts load <id> step next finish run regs mem [addr] dis [addr] log hist\nstack types screen serial undo [n] redo [n] break bp bpts watch wp wpts setr setm setw setc goto\ncheckpoint restore reset help quit\n"
s_dbg_prompt:
.str "> "
s_dbg_help:
.str "help"
s_dbg_step:
.str "step"
s_dbg_run:
.str "run"
s_dbg_regs:
.str "regs"
s_dbg_hist:
.str "hist"
s_dbg_stack:
.str "stack"
s_dbg_types:
.str "types"
s_dbg_dis:
.str "dis"
s_dbg_mem:
.str "mem"
s_dbg_log:
.str "log"
s_dbg_nolog:
.str "no log\n"
s_dbg_badarg:
.str "bad argument\n"
s_dbg_noundo:
.str "no undo\n"
s_dbg_noredo:
.str "no redo\n"
s_dbg_nockpt:
.str "no checkpoint\n"
s_dbg_noser:
.str "no serial\n"
s_dbg_on:
.str " +"
s_dbg_off:
.str " -"
s_dbg_next:
.str "next"
s_dbg_finish:
.str "finish"
s_dbg_serial:
.str "serial"
s_dbg_screen:
.str "screen"
s_dbg_setr:
.str "setr"
s_dbg_setw:
.str "setw"
s_dbg_setc:
.str "setc"
s_dbg_setm:
.str "setm"
s_dbg_goto:
.str "goto"
s_dbg_bpcmd:
.str "bp"
s_dbg_wpcmd:
.str "wp"
s_dbg_bpts:
.str "bpts"
s_dbg_wpts:
.str "wpts"
s_dbg_checkpoint:
.str "checkpoint"
s_dbg_restore:
.str "restore"
s_dbg_redo:
.str "redo"
s_dbg_undo:
.str "undo"
s_dbg_watch:
.str "watch"
s_dbg_break:
.str "break"
s_dbg_reset:
.str "reset"
s_dbg_quit:
.str "quit"
s_dbg_exit:
.str "exit"
s_dbg_helpfull:
.str "carts load <id> step next finish run regs mem [addr] dis [addr] log hist stack types screen serial undo [n] redo [n] break bp bpts watch wp wpts setr setm setw setc goto checkpoint restore reset quit\n"
s_dbg_carts_cmd:
.str "carts"
s_dbg_carts:
.str "CARTS\n"
s_dbg_load:
.str "load"
s_dbg_loaded:
.str "loaded\n"
s_dbg_nocart:
.str "no cart\n"
s_dbg_histp:
.str "HIST "
s_dbg_stackp:
.str "STACK "
s_dbg_typesp:
.str "TYPES "
s_dbg_empty:
.str "empty\n"
s_dbg_bp:
.str "BP="
s_dbg_w:
.str "W="
s_dbg_resetmsg:
.str "reset\n"
dbg_tnames:
.word @dt0,@dt1,@dt2,@dt3,@dt4,@dt5,@dt6,@dt7
.word @dt8,@dt9,@dt10,@dt11,@dt12,@dt13,@dt14,@dt15
dt0:
.str "FC"
dt1:
.str "FM"
dt2:
.str "FD"
dt3:
.str "FS"
dt4:
.str "PC"
dt5:
.str "PM"
dt6:
.str "PD"
dt7:
.str "PS"
dt8:
.str "WC"
dt9:
.str "WM"
dt10:
.str "WD"
dt11:
.str "WS"
dt12:
.str "IC"
dt13:
.str "IM"
dt14:
.str "ID"
dt15:
.str "IS"

; ====================== SETTINGS (kind 4) ======================
; A0 selected row (0 x86, 1 Galaxy A32 5G, 2 RISC-V disabled, 3 custom)  A1 custom W  A2 custom H  A3 custom field (0 W, 1 H)  A5 message code
; A mode change arms a 10 s TICK countdown: ENTER keeps, ESC (or the timeout) reverts to the previous mode. While armed g_onkey routes every key to st_pendkey.
st_init:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@st_wid
CALL @wm_wbase
MOVI r2,800
ST r2,r1,#W_A1
MOVI r2,600
ST r2,r1,#W_A2
SUB r14,r14,r13
LD r15,r14,0
RET
st_wid:
.word 0
st_pend:
.word 0
st_t0:
.word 0
st_ow:
.word 0
st_oh:
.word 0
st_sec:
.word 0
st_items:
.word @s_i0,#GUI_W,#GUI_H,15
.word @s_i1,720,1600,15
.word @s_i2,0,0,8
.word @s_i3,0,0,15
st_msgs:
.word @s_e,@s_m1,@s_m2,@s_m3,@s_m4,@s_m5
t_set:
.str "SETTINGS"
s_st0:
.str "DISPLAY MODE"
s_cur:
.str "CURRENT"
s_i0:
.str "X86 PC"
s_i1:
.str "GALAXY A32 5G"
s_i2:
.str "RISC-V"
s_i3:
.str "CUSTOM"
s_dis:
.str "DISABLED"
s_e:
.str ""
s_m1:
.str "RISC-V IS NOT AVAILABLE"
s_m2:
.str "OUT OF RANGE: W 320-1920 (X8) H 200-1600 W*H<=2M"
s_m3:
.str "MODE KEPT"
s_m4:
.str "REVERTED TO THE PREVIOUS MODE"
s_m5:
.str "THAT MODE IS ALREADY ACTIVE"
s_sh1:
.str "UP/DOWN SELECT   ENTER APPLY"
s_sh2:
.str "CUSTOM: LEFT/RIGHT FIELD  0-9  BKSP"
s_keep:
.str "KEEP THIS MODE?  ENTER = KEEP   ESC = REVERT"
s_secs:
.str " SEC UNTIL AUTOMATIC REVERT"
; st_draw r1=id
st_draw:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@sd_id
CALL @g_clr
LD r1,r0,@sd_id
CALL @tx_org
LD r1,r0,@sd_id
CALL @wm_wbase
ST r1,r0,@sd_wb
MOVI r1,0
MOVI r2,0
MOVI r3,@s_st0
MOVI r4,#C_YEL
CALL @tx_s
MOVI r1,0
MOVI r2,1
MOVI r3,@s_cur
MOVI r4,#C_CY
CALL @tx_s
MOVI r1,72
MOVI r2,1
LD r3,r0,@fb_w
LD r4,r0,@fb_h
MOVI r5,#C_TXT
MOVI r6,#C_TXT
CALL @tx_wh
ST r0,r0,@sd_i
sd_l:
LD r1,r0,@sd_i
MOVI r2,4
CMP r1,r2
JMP[GE] @sd_after
SHL r5,r1,2
MOVI r6,@st_items
ADD r5,r5,r6
ST r5,r0,@sd_p
LD r6,r5,3
LD r3,r0,@sd_wb
LD r4,r3,#W_A0
CMP r1,r4
JMP[NE] @sd_nsel
MOVI r6,#C_YEL
MOVI r1,0
LD r2,r0,@sd_i
MOVI r3,3
ADD r2,r2,r3
MOVI r3,62
MOVI r4,#C_YEL
ST r6,r0,@sd_col
CALL @tx_c
LD r6,r0,@sd_col
sd_nsel:
ST r6,r0,@sd_col
LD r5,r0,@sd_p
LD r3,r5,0
MOVI r1,16
LD r2,r0,@sd_i
MOVI r5,3
ADD r2,r2,r5
LD r4,r0,@sd_col
CALL @tx_s
LD r1,r0,@sd_i
MOVI r2,3
CMP r1,r2
JMP[EQ] @sd_cust
MOVI r2,2
CMP r1,r2
JMP[EQ] @sd_dis
LD r5,r0,@sd_p
LD r3,r5,1
LD r4,r5,2
MOVI r1,136
LD r2,r0,@sd_i
MOVI r6,3
ADD r2,r2,r6
LD r5,r0,@sd_col
ADD r6,r5,r0
CALL @tx_wh
JMP @sd_next
sd_dis:
MOVI r1,136
LD r2,r0,@sd_i
MOVI r6,3
ADD r2,r2,r6
MOVI r3,@s_dis
LD r4,r0,@sd_col
CALL @tx_s
JMP @sd_next
sd_cust:
LD r5,r0,@sd_wb
LD r3,r5,#W_A1
LD r4,r5,#W_A2
LD r6,r5,#W_A3
MOVI r8,15
MOVI r9,15
CMP r6,r0
MOVI[EQ] r8,14
CMP r6,r13
MOVI[EQ] r9,14
MOVI r1,136
LD r2,r0,@sd_i
MOVI r6,3
ADD r2,r2,r6
ADD r5,r8,r0
ADD r6,r9,r0
CALL @tx_wh
sd_next:
LD r1,r0,@sd_i
ADD r1,r1,r13
ST r1,r0,@sd_i
JMP @sd_l
sd_after:
LD r5,r0,@sd_wb
LD r6,r5,#W_A5
MOVI r7,@st_msgs
ADD r7,r7,r6
LD r3,r7,0
MOVI r1,0
MOVI r2,8
MOVI r4,#C_YEL
CALL @tx_s
MOVI r1,0
MOVI r2,10
MOVI r3,@s_sh1
MOVI r4,#C_DIM
CALL @tx_s
MOVI r1,0
MOVI r2,11
MOVI r3,@s_sh2
MOVI r4,#C_DIM
CALL @tx_s
LD r5,r0,@st_pend
CMP r5,r0
JMP[EQ] @sd_done
MOVI r1,0
MOVI r2,13
MOVI r3,@s_keep
MOVI r4,#C_YEL
CALL @tx_s
TICK r5
LD r6,r0,@st_t0
SUB r5,r5,r6
MOVI r6,1000
DIVU r5,r5,r6
MOVI r6,10
MOVI r3,0
CMP r5,r6
JMP[GE] @sd_z
SUB r3,r6,r5
sd_z:
MOVI r1,0
MOVI r2,14
MOVI r4,#C_GRN
CALL @tx_d
CALL @tx_end
MOVI r2,14
MOVI r3,@s_secs
MOVI r4,#C_GRN
CALL @tx_s
sd_done:
SUB r14,r14,r13
LD r15,r14,0
RET
sd_id:
.word 0
sd_wb:
.word 0
sd_i:
.word 0
sd_p:
.word 0
sd_col:
.word 0
; st_key r1=id r3=key
st_key:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@sk_id
ST r3,r0,@sk_k
CALL @wm_wbase
ST r1,r0,@sk_wb
ST r0,r1,#W_A5
LD r3,r0,@sk_k
LD r4,r1,#W_A0
MOVI r5,0x110
CMP r3,r5
JMP[EQ] @sk_up
MOVI r5,0x111
CMP r3,r5
JMP[EQ] @sk_dn
MOVI r5,13
CMP r3,r5
JMP[EQ] @sk_apply
MOVI r5,3
CMP r4,r5
JMP[NE] @sk_draw
MOVI r5,0x112
CMP r3,r5
JMP[EQ] @sk_f0
MOVI r5,0x113
CMP r3,r5
JMP[EQ] @sk_f1
MOVI r5,8
CMP r3,r5
JMP[EQ] @sk_bs
MOVI r5,48
CMP r3,r5
JMP[LT] @sk_draw
MOVI r5,57
CMP r3,r5
JMP[GT] @sk_draw
MOVI r5,48
SUB r3,r3,r5
LD r6,r1,#W_A3
ADD r7,r1,r6
LD r8,r7,#W_A1
MOVI r9,10
MUL r8,r8,r9
ADD r8,r8,r3
MOVI r9,9999
CMP r8,r9
JMP[GT] @sk_draw
ST r8,r7,#W_A1
JMP @sk_draw
sk_bs:
LD r6,r1,#W_A3
ADD r7,r1,r6
LD r8,r7,#W_A1
MOVI r9,10
DIVU r8,r8,r9
ST r8,r7,#W_A1
JMP @sk_draw
sk_f0:
ST r0,r1,#W_A3
JMP @sk_draw
sk_f1:
ST r13,r1,#W_A3
JMP @sk_draw
sk_up:
CMP r4,r0
JMP[EQ] @sk_draw
SUB r4,r4,r13
ST r4,r1,#W_A0
JMP @sk_draw
sk_dn:
MOVI r5,3
CMP r4,r5
JMP[GE] @sk_draw
ADD r4,r4,r13
ST r4,r1,#W_A0
JMP @sk_draw
sk_apply:
CALL @st_do
sk_draw:
LD r1,r0,@sk_id
CALL @st_draw
SUB r14,r14,r13
LD r15,r14,0
RET
sk_id:
.word 0
sk_k:
.word 0
sk_wb:
.word 0
; st_do : apply the selected row (A5 gets a message when nothing is applied)
st_do:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@sk_wb
LD r4,r1,#W_A0
MOVI r5,2
CMP r4,r5
JMP[EQ] @sdo_rv
MOVI r5,3
CMP r4,r5
JMP[EQ] @sdo_cu
SHL r4,r4,2
MOVI r5,@st_items
ADD r4,r4,r5
LD r2,r4,1
LD r3,r4,2
JMP @sdo_go
sdo_cu:
LD r2,r1,#W_A1
LD r3,r1,#W_A2
MOVI r5,0xFFF8
BOOL.8 r2,r2,r5
MOVI r5,320
CMP r2,r5
JMP[LT] @sdo_bad
MOVI r5,1920
CMP r2,r5
JMP[GT] @sdo_bad
MOVI r5,200
CMP r3,r5
JMP[LT] @sdo_bad
MOVI r5,1600
CMP r3,r5
JMP[GT] @sdo_bad
MUL r5,r2,r3
MOVI r6,0x8480
MOVHI r6,0x1E
CMP r5,r6
JMP[GT] @sdo_bad
ST r2,r1,#W_A1
sdo_go:
LD r5,r0,@fb_w
CMP r2,r5
JMP[NE] @sdo_diff
LD r5,r0,@fb_h
CMP r3,r5
JMP[EQ] @sdo_same
sdo_diff:
CALL @st_apply
JMP @sdo_ret
sdo_same:
MOVI r5,5
JMP @sdo_msg
sdo_bad:
MOVI r5,2
JMP @sdo_msg
sdo_rv:
MOVI r5,1
sdo_msg:
ST r5,r1,#W_A5
sdo_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
; st_apply r2=w r3=h : remember the current mode, arm the countdown, switch
; st_mode r1 = w<<16|h : switch the display, re-fit every window, reseed the lattice, redraw
st_mode:
ST r15,r14,0
ADD r14,r14,r13
CALL @fb_init_mode
CALL @st_refit
ST r0,r0,@ls_w
ST r13,r0,@wm_redraw
SUB r14,r14,r13
LD r15,r14,0
RET
; st_refit : un-enlarge, then clamp every live window into the new screen
st_refit:
MOVI r1,0
srf_l:
MOVI r2,#MAXW
CMP r1,r2
RET[GE]
SHL r2,r1,5
MOVI r3,#WTL
MOVHI r3,#WTH
ADD r2,r2,r3
LD r3,r2,#W_ALIVE
CMP r3,r0
JMP[EQ] @srf_n
LD r3,r2,#W_FLAGS
CMP r3,r0
JMP[EQ] @srf_c
LD r3,r2,#W_SX
ST r3,r2,#W_X
LD r3,r2,#W_SY
ST r3,r2,#W_Y
LD r3,r2,#W_SW
ST r3,r2,#W_W
LD r3,r2,#W_SH
ST r3,r2,#W_H
ST r0,r2,#W_FLAGS
srf_c:
LD r4,r2,#W_W
LD r5,r0,@fb_w
CMP r4,r5
JMP[LE] @srf_w
ADD r4,r5,r0
ST r4,r2,#W_W
srf_w:
LD r6,r2,#W_H
LD r5,r0,@fb_h
MOVI r7,#TOPH
SUB r5,r5,r7
CMP r6,r5
JMP[LE] @srf_h
ADD r6,r5,r0
ST r6,r2,#W_H
srf_h:
LD r3,r2,#W_X
ADD r7,r3,r4
LD r5,r0,@fb_w
CMP r7,r5
JMP[LE] @srf_x
SUB r3,r5,r4
ST r3,r2,#W_X
srf_x:
LD r3,r2,#W_Y
ADD r7,r3,r6
LD r5,r0,@fb_h
CMP r7,r5
JMP[LE] @srf_y
SUB r3,r5,r6
srf_y:
MOVI r7,#TOPH
CMP r3,r7
JMP[GE] @srf_s
ADD r3,r7,r0
srf_s:
ST r3,r2,#W_Y
srf_n:
ADD r1,r1,r13
JMP @srf_l
; st_revert : back to the remembered mode
; st_pendkey r1=key : while the countdown runs ENTER keeps and ESC reverts; every other key is ignored
st_pendkey:
ST r15,r14,0
ADD r14,r14,r13
MOVI r2,13
CMP r1,r2
JMP[EQ] @pk_keep
MOVI r2,27
CMP r1,r2
JMP[EQ] @pk_rev
JMP @pk_ret
pk_keep:
ST r0,r0,@st_pend
MOVI r5,3
JMP @pk_msg
pk_rev:
CALL @st_revert
MOVI r5,4
pk_msg:
LD r1,r0,@st_wid
CALL @wm_wbase
ST r5,r1,#W_A5
ST r13,r0,@wm_redraw
pk_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
; st_tick r1=id : countdown; revert at 10 s, redraw the banner once per second
st_tick:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@stt_id
LD r2,r0,@st_pend
CMP r2,r0
JMP[EQ] @stt_ret
TICK r2
LD r3,r0,@st_t0
SUB r2,r2,r3
MOVI r3,#MODE_TMO
CMP r2,r3
JMP[LT] @stt_wait
CALL @st_revert
LD r1,r0,@st_wid
CALL @wm_wbase
MOVI r2,4
ST r2,r1,#W_A5
JMP @stt_ret
stt_wait:
MOVI r3,1000
DIVU r2,r2,r3
LD r3,r0,@st_sec
CMP r2,r3
JMP[EQ] @stt_ret
ST r2,r0,@st_sec
LD r1,r0,@stt_id
CALL @wm_covered
CMP r1,r0
JMP[NE] @stt_full
LD r1,r0,@stt_id
CALL @st_draw
JMP @stt_ret
stt_full:
ST r13,r0,@wm_redraw
stt_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
stt_id:
.word 0
; ====================== NaNNet (kind 5): connection UI, no NIC driver yet ======================
; A0 selected row (0 connect, 1 address mode, 2 DNS mode)  A1 0 DHCP / 1 STATIC  A2 0 AUTO / 1 MANUAL  A3 link (0 idle, 1 probing, 2 no driver, 3 no adapter)  A4 probe start (TICK)
nn_init:
ST r15,r14,0
ADD r14,r14,r13
CALL @pci_scan
CALL @pci_nic
SUB r14,r14,r13
LD r15,r14,0
RET
nn_nic:
.word 0
t_net:
.str "NaNNet"
s_n0:
.str "NaNNet  NETWORK CONTROL  (DRIVER PENDING)"
s_n1:
.str "ADAPTER"
s_n2:
.str "STATUS"
s_n3:
.str "NONE ON PCI BUS 0"
s_n4:
.str "CONNECT"
s_n5:
.str "ADDRESS"
s_n6:
.str "DNS"
s_n7:
.str "HOST"
s_n8:
.str "NAN0S"
s_nh:
.str "UP/DOWN SELECT   ENTER OR LEFT/RIGHT CHANGE"
s_dhcp:
.str "DHCP"
s_stat:
.str "STATIC"
s_auto:
.str "AUTO"
s_man:
.str "MANUAL"
s_l0:
.str "DISCONNECTED"
s_l1:
.str "PROBING"
s_l2:
.str "ADAPTER FOUND, NO DRIVER YET (STUB)"
s_l3:
.str "NO ADAPTER FOUND"
s_io:
.str "IO"
nn_ls:
.word @s_l0,@s_l1,@s_l2,@s_l3
; nn_draw r1=id
nn_draw:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@nd_id
CALL @g_clr
LD r1,r0,@nd_id
CALL @tx_org
LD r1,r0,@nd_id
CALL @wm_wbase
ST r1,r0,@nd_wb
MOVI r1,0
MOVI r2,0
MOVI r3,@s_n0
MOVI r4,#C_YEL
CALL @tx_s
MOVI r1,0
MOVI r2,2
MOVI r3,@s_n1
MOVI r4,#C_CY
CALL @tx_s
LD r5,r0,@nn_nic
CMP r5,r0
JMP[NE] @nd_have
MOVI r1,72
MOVI r2,2
MOVI r3,@s_n3
MOVI r4,#C_DIM
CALL @tx_s
JMP @nd_stat
nd_have:
LD r3,r5,1
SHR r3,r3,16
MOVI r1,72
MOVI r2,2
MOVI r4,4
MOVI r5,#C_TXT
CALL @tx_h
MOVI r1,104
MOVI r2,2
MOVI r3,58
MOVI r4,#C_DIM
CALL @tx_c
LD r5,r0,@nn_nic
LD r3,r5,1
MOVI r6,0xFFFF
BOOL.8 r3,r3,r6
MOVI r1,112
MOVI r2,2
MOVI r4,4
MOVI r5,#C_TXT
CALL @tx_h
MOVI r1,168
MOVI r2,2
MOVI r3,@s_io
MOVI r4,#C_CY
CALL @tx_s
LD r5,r0,@nn_nic
LD r3,r5,3
MOVI r6,0xFFFC
BOOL.8 r3,r3,r6
MOVI r1,192
MOVI r2,2
MOVI r4,4
MOVI r5,#C_TXT
CALL @tx_h
nd_stat:
MOVI r1,0
MOVI r2,3
MOVI r3,@s_n2
MOVI r4,#C_CY
CALL @tx_s
LD r5,r0,@nd_wb
LD r6,r5,#W_A3
MOVI r7,@nn_ls
ADD r7,r7,r6
LD r3,r7,0
MOVI r1,72
MOVI r2,3
MOVI r4,#C_TXT
MOVI r8,2
CMP r6,r8
JMP[LT] @nd_sc
MOVI r4,#C_YEL
nd_sc:
CALL @tx_s
LD r5,r0,@nd_wb
LD r6,r5,#W_A3
CMP r6,r13
JMP[NE] @nd_rows
LD r5,r0,@nd_wb
LD r6,r5,#W_A4
TICK r7
SUB r7,r7,r6
MOVI r6,250
DIVU r7,r7,r6
MOVI r6,3
BOOL.8 r7,r7,r6
ADD r7,r7,r13
ST r7,r0,@nd_dots
ST r0,r0,@nd_i
nd_dl:
LD r1,r0,@nd_i
LD r2,r0,@nd_dots
CMP r1,r2
JMP[GE] @nd_rows
MOVI r2,8
MUL r1,r1,r2
MOVI r2,128
ADD r1,r1,r2
MOVI r2,3
MOVI r3,46
MOVI r4,#C_TXT
CALL @tx_c
LD r1,r0,@nd_i
ADD r1,r1,r13
ST r1,r0,@nd_i
JMP @nd_dl
nd_rows:
ST r0,r0,@nd_i
nd_rl:
LD r1,r0,@nd_i
MOVI r2,3
CMP r1,r2
JMP[GE] @nd_host
LD r5,r0,@nd_wb
LD r6,r5,#W_A0
MOVI r4,#C_TXT
CMP r1,r6
JMP[NE] @nd_nsel
MOVI r4,#C_YEL
ST r4,r0,@nd_col
MOVI r1,0
LD r2,r0,@nd_i
MOVI r3,5
ADD r2,r2,r3
MOVI r3,62
CALL @tx_c
LD r4,r0,@nd_col
LD r1,r0,@nd_i
nd_nsel:
ST r4,r0,@nd_col
MOVI r7,@nn_lab
LD r1,r0,@nd_i
ADD r7,r7,r1
LD r3,r7,0
MOVI r1,16
LD r2,r0,@nd_i
MOVI r5,5
ADD r2,r2,r5
LD r4,r0,@nd_col
CALL @tx_s
LD r1,r0,@nd_i
CMP r1,r0
JMP[EQ] @nd_next
LD r5,r0,@nd_wb
ADD r6,r5,r1
LD r7,r6,#W_A0
SUB r8,r1,r13
SHL r8,r8,1
ADD r8,r8,r7
MOVI r9,@nn_val
ADD r8,r8,r9
LD r3,r8,0
MOVI r1,88
LD r2,r0,@nd_i
MOVI r5,5
ADD r2,r2,r5
LD r4,r0,@nd_col
CALL @tx_s
nd_next:
LD r1,r0,@nd_i
ADD r1,r1,r13
ST r1,r0,@nd_i
JMP @nd_rl
nd_host:
MOVI r1,0
MOVI r2,9
MOVI r3,@s_n7
MOVI r4,#C_CY
CALL @tx_s
MOVI r1,72
MOVI r2,9
MOVI r3,@s_n8
MOVI r4,#C_TXT
CALL @tx_s
MOVI r1,0
MOVI r2,11
MOVI r3,@s_nh
MOVI r4,#C_DIM
CALL @tx_s
SUB r14,r14,r13
LD r15,r14,0
RET
nd_id:
.word 0
nd_wb:
.word 0
nd_i:
.word 0
nd_col:
.word 0
nd_dots:
.word 0
nn_lab:
.word @s_n4,@s_n5,@s_n6
nn_val:
.word @s_dhcp,@s_stat,@s_auto,@s_man
; nn_key r1=id r3=key : UP/DOWN row, ENTER on CONNECT probes, ENTER/LEFT/RIGHT flips ADDRESS (DHCP/STATIC) and DNS (AUTO/MANUAL) by XOR
nn_key:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@nk_id
CALL @wm_wbase
LD r4,r1,#W_A0
LD r3,r0,@g_key
MOVI r5,0x110
CMP r3,r5
JMP[EQ] @nk_up
MOVI r5,0x111
CMP r3,r5
JMP[EQ] @nk_dn
MOVI r5,13
CMP r3,r5
JMP[EQ] @nk_act
MOVI r5,0x112
CMP r3,r5
JMP[EQ] @nk_tog
MOVI r5,0x113
CMP r3,r5
JMP[EQ] @nk_tog
JMP @nk_draw
nk_up:
CMP r4,r0
JMP[EQ] @nk_draw
SUB r4,r4,r13
ST r4,r1,#W_A0
JMP @nk_draw
nk_dn:
MOVI r5,2
CMP r4,r5
JMP[GE] @nk_draw
ADD r4,r4,r13
ST r4,r1,#W_A0
JMP @nk_draw
nk_act:
CMP r4,r0
JMP[NE] @nk_tog
ST r13,r1,#W_A3
TICK r5
ST r5,r1,#W_A4
JMP @nk_draw
nk_tog:
CMP r4,r0
JMP[EQ] @nk_draw
ADD r6,r1,r4
LD r7,r6,#W_A0
BOOL.6 r7,r7,r13
ST r7,r6,#W_A0
nk_draw:
LD r1,r0,@nk_id
CALL @nn_draw
SUB r14,r14,r13
LD r15,r14,0
RET
nk_id:
.word 0
; nn_tick r1=id : probe ends after 1.5 s (found -> no driver stub, none -> no adapter); dots animate while probing
nn_tick:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@nt_id
CALL @wm_wbase
LD r2,r1,#W_A3
CMP r2,r13
JMP[NE] @nt_ret
LD r3,r1,#W_A4
TICK r4
SUB r4,r4,r3
MOVI r5,1500
CMP r4,r5
JMP[LT] @nt_anim
LD r5,r0,@nn_nic
MOVI r6,2
CMP r5,r0
MOVI[EQ] r6,3
ST r6,r1,#W_A3
nt_anim:
LD r1,r0,@nt_id
CALL @wm_covered
CMP r1,r0
JMP[NE] @nt_ret
LD r1,r0,@nt_id
CALL @nn_draw
nt_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
nt_id:
.word 0
; ====================== PCI (bus 0) ======================
; entries x4 words at PCIT: bdf, ven<<16|dev, class code dword (class<<24|sub<<16|progif<<8|rev), BAR0. Every word is stored as CLASS 6 (STW) and read back with LDN: a bad head or foreign class drops the entry (gate-style integrity).
; pci_rd r1=bdf r2=offset -> r1 = config dword (OUTL 0xCF8, then two INW at 0xCFC/0xCFE). Clobbers r1-r7.
pci_rd:
SHL r3,r1,8
BOOL.14 r3,r3,r2
MOVI r4,0
MOVHI r4,0x8000
BOOL.14 r3,r3,r4
MOVI r5,0xCF8
OUTL r3,r5
MOVI r5,0xCFC
INW r6,r5
MOVI r5,0xCFE
INW r7,r5
SHL r7,r7,16
BOOL.14 r1,r6,r7
RET
pci_scan:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,@pci_n
ST r0,r0,@ps_d
ps_dl:
LD r1,r0,@ps_d
MOVI r2,32
CMP r1,r2
JMP[GE] @ps_done
ST r0,r0,@ps_f
ST r0,r0,@ps_mf
ps_fl:
LD r1,r0,@ps_f
MOVI r2,8
CMP r1,r2
JMP[GE] @ps_dn
LD r1,r0,@ps_d
SHL r1,r1,3
LD r2,r0,@ps_f
ADD r1,r1,r2
ST r1,r0,@ps_b
MOVI r2,0
CALL @pci_rd
ST r1,r0,@ps_v
MOVI r2,0xFFFF
BOOL.8 r3,r1,r2
CMP r3,r2
JMP[EQ] @ps_nf
CMP r3,r0
JMP[EQ] @ps_nf
LD r2,r0,@ps_f
CMP r2,r0
JMP[NE] @ps_st
LD r1,r0,@ps_b
MOVI r2,12
CALL @pci_rd
SHR r1,r1,23
MOVI r2,1
BOOL.8 r1,r1,r2
ST r1,r0,@ps_mf
ps_st:
LD r4,r0,@pci_n
MOVI r5,#PCIMAX
CMP r4,r5
JMP[GE] @ps_nf
SHL r4,r4,2
MOVI r5,0x300
MOVHI r5,5
ADD r4,r4,r5
ST r4,r0,@ps_e
MOVI r6,6
LD r1,r0,@ps_b
STW r1,r4,r6
LD r1,r0,@ps_v
MOVI r2,0xFFFF
BOOL.8 r3,r1,r2
SHL r3,r3,16
SHR r1,r1,16
BOOL.14 r1,r1,r3
LD r4,r0,@ps_e
ADD r5,r4,r13
MOVI r6,6
STW r1,r5,r6
LD r1,r0,@ps_b
MOVI r2,8
CALL @pci_rd
LD r4,r0,@ps_e
MOVI r5,2
ADD r5,r4,r5
MOVI r6,6
STW r1,r5,r6
LD r1,r0,@ps_b
MOVI r2,16
CALL @pci_rd
LD r4,r0,@ps_e
MOVI r5,3
ADD r5,r4,r5
MOVI r6,6
STW r1,r5,r6
LD r4,r0,@pci_n
ADD r4,r4,r13
ST r4,r0,@pci_n
ps_nf:
LD r1,r0,@ps_f
LD r2,r0,@ps_mf
CMP r2,r0
JMP[NE] @ps_nx
CMP r1,r0
JMP[NE] @ps_nx
MOVI r1,7
ps_nx:
ADD r1,r1,r13
ST r1,r0,@ps_f
JMP @ps_fl
ps_dn:
LD r1,r0,@ps_d
ADD r1,r1,r13
ST r1,r0,@ps_d
JMP @ps_dl
ps_done:
SUB r14,r14,r13
LD r15,r14,0
RET
pci_n:
.word 0
ps_d:
.word 0
ps_f:
.word 0
ps_mf:
.word 0
ps_b:
.word 0
ps_v:
.word 0
ps_e:
.word 0
; pci_nic : nn_nic = first class-2 (network) entry whose words still read back as class 6, else 0
pci_nic:
ST r0,r0,@nn_nic
MOVI r1,0
pn_l:
LD r2,r0,@pci_n
CMP r1,r2
RET[GE]
SHL r3,r1,2
MOVI r4,0x300
MOVHI r4,5
ADD r3,r3,r4
ADD r5,r3,r13
LDN r6,r5,0
MOVI r7,6
CMP r6,r7
JMP[NE] @pn_n
LD r6,r3,2
SHR r6,r6,24
MOVI r7,2
CMP r6,r7
JMP[NE] @pn_n
ST r3,r0,@nn_nic
RET
pn_n:
ADD r1,r1,r13
JMP @pn_l
; ====================== MODE RECORD: DOUBLE-ENDIAN SAVE ======================
; The mode to revert to is kept as a class-6 word plus its BSWAPM mirror (class rot2(6)=9, payload byte-reversed).
; st_load re-mirrors a scratch copy, so a damaged word fails the class check or the payload compare and falls back to 1024x768.
; st_save r2=w r3=h
st_save:
SHL r4,r2,16
ADD r4,r4,r3
MOVI r5,@sv_rec
MOVI r6,6
STW r4,r5,r6
ADD r7,r5,r13
MOVI r8,1
BCOPY r7,r5,r8
BSWAPM r7,0
RET
; st_load -> r1 = w<<16|h
st_load:
MOVI r5,@sv_rec
LDN r6,r5,0
MOVI r7,6
CMP r6,r7
JMP[NE] @sl_bad
ADD r7,r5,r13
LDN r6,r7,0
MOVI r8,9
CMP r6,r8
JMP[NE] @sl_bad
ADD r9,r7,r13
MOVI r8,1
BCOPY r9,r7,r8
BSWAPM r9,0
LDN r6,r9,0
MOVI r8,6
CMP r6,r8
JMP[NE] @sl_bad
LD r10,r9,0
LD r11,r5,0
CMP r10,r11
JMP[NE] @sl_bad
ADD r1,r11,r0
RET
sl_bad:
MOVI r1,#GUI_H
MOVI r2,#GUI_W
SHL r2,r2,16
ADD r1,r1,r2
RET
sv_rec:
.word 0,0,0
; st_apply r2=w r3=h : save the current mode (double-endian), arm the countdown, switch
st_apply:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,@sa_w
ST r3,r0,@sa_h
LD r2,r0,@fb_w
LD r3,r0,@fb_h
CALL @st_save
ST r13,r0,@st_pend
ST r0,r0,@st_sec
TICK r5
ST r5,r0,@st_t0
LD r2,r0,@sa_w
SHL r1,r2,16
LD r3,r0,@sa_h
ADD r1,r1,r3
CALL @st_mode
SUB r14,r14,r13
LD r15,r14,0
RET
sa_w:
.word 0
sa_h:
.word 0
; st_revert : back to the saved mode
st_revert:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,@st_pend
CALL @st_load
CALL @st_mode
SUB r14,r14,r13
LD r15,r14,0
RET
; ====================== UTILITIES (kind 6) ======================
; CPUID registers are stored as words: EBX,EDX,ECX of leaf 0 ARE the vendor string (4 chars per word), leaves 0x80000002-4 are the brand string.
; TSC low is also shown through its mirror: a class-6 word, BSWAPM, payload = the byte-reversed (big-endian face) value.
.equ IDBUF 0x50000
ut_key:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@uk_id
ST r3,r0,@uk_k
MOVI r4,51
CMP r3,r4
JMP[NE] @uk_done
MOVI r1,#DBG_KIND
CALL @gui_open_new
uk_done:
SUB r14,r14,r13
LD r15,r14,0
RET
uk_id:
.word 0
uk_k:
.word 0

ut_init:
ST r15,r14,0
ADD r14,r14,r13
CALL @ut_cpu
CALL @ut_atas
CALL @pci_scan
CALL @ut_mem
TICK r1
ST r1,r0,@ut_t0
RDTSC r2,r0
ST r2,r0,@ut_c0
SUB r14,r14,r13
LD r15,r14,0
RET
; ut_mem: guest word-space size by address aliasing (write a marker at Q+n, see whether Q changed; Q's word is saved/restored),
; and the CPU's long-mode bit (CPUID 0x80000001 EDX bit 29) for the ARCH row.
ut_mem:
MOVI r5,@ut_pr
LD r6,r5,0
ST r6,r0,@um_sv
MOVI r8,0
MOVHI r8,1
um_l:
MOVI r9,0
MOVHI r9,0x1000
CMP r8,r9
JMP[GT] @um_fin
MOVI r5,@ut_pr
ADD r10,r5,r8
ST r0,r5,0
LD r6,r0,@um_pat
ST r6,r10,0
LD r7,r5,0
CMP r7,r6
JMP[EQ] @um_fin
LD r7,r10,0
CMP r7,r6
JMP[NE] @um_fin
ST r0,r10,0
ADD r8,r8,r8
JMP @um_l
um_fin:
ST r8,r0,@um_w
MOVI r5,@ut_pr
LD r6,r0,@um_sv
ST r6,r5,0
ST r0,r0,@um_lm
MOVI r1,0
MOVHI r1,0x8000
MOVI r2,0
CPUID r3,r1,r2
MOVI r4,1
MOVHI r4,0x8000
CMP r3,r4
RET[LT]
MOVI r1,1
MOVHI r1,0x8000
MOVI r2,3
CPUID r3,r1,r2
SHR r3,r3,29
BOOL.8 r3,r3,r13
ST r3,r0,@um_lm
RET
ut_pr:
.word 0
um_sv:
.word 0
um_w:
.word 0
um_lm:
.word 0
um_pat:
.word 0x5A5AC3C3
ut_cpu:
MOVI r1,0
MOVI r5,@ut_cv
MOVI r2,1
CPUID r3,r1,r2
ST r3,r5,0
MOVI r2,3
CPUID r3,r1,r2
ST r3,r5,1
MOVI r2,2
CPUID r3,r1,r2
ST r3,r5,2
MOVI r1,1
MOVI r2,0
CPUID r3,r1,r2
ST r3,r0,@ut_sig
MOVI r2,2
CPUID r3,r1,r2
ST r3,r0,@ut_ecx
MOVI r2,3
CPUID r3,r1,r2
ST r3,r0,@ut_edx
LD r3,r0,@ut_sig
SHR r4,r3,8
MOVI r5,15
BOOL.8 r4,r4,r5
CMP r4,r5
JMP[NE] @uc_f
SHR r6,r3,20
MOVI r7,255
BOOL.8 r6,r6,r7
ADD r4,r4,r6
uc_f:
ST r4,r0,@ut_fam
SHR r4,r3,4
BOOL.8 r4,r4,r5
SHR r6,r3,16
BOOL.8 r6,r6,r5
SHL r6,r6,4
BOOL.14 r4,r4,r6
ST r4,r0,@ut_mod
BOOL.8 r4,r3,r5
ST r4,r0,@ut_stp
MOVI r1,0
MOVHI r1,0x8000
MOVI r2,0
CPUID r3,r1,r2
MOVI r4,4
MOVHI r4,0x8000
CMP r3,r4
RET[LT]
ST r0,r0,@uc_l
uc_l1:
LD r6,r0,@uc_l
MOVI r7,3
CMP r6,r7
RET[GE]
MOVI r1,2
MOVHI r1,0x8000
ADD r1,r1,r6
MOVI r2,0
uc_r:
MOVI r7,4
CMP r2,r7
JMP[GE] @uc_ln
CPUID r3,r1,r2
SHL r8,r6,2
ADD r8,r8,r2
MOVI r9,@ut_br
ADD r8,r8,r9
ST r3,r8,0
ADD r2,r2,r13
JMP @uc_r
uc_ln:
LD r6,r0,@uc_l
ADD r6,r6,r13
ST r6,r0,@uc_l
JMP @uc_l1
uc_l:
.word 0
; ut_atas : IDENTIFY all four slots (primary/secondary x master/slave)
ut_atas:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,@ua_s
ua_l:
LD r1,r0,@ua_s
MOVI r2,4
CMP r1,r2
JMP[GE] @ua_d
CALL @ut_ide
LD r1,r0,@ua_s
ADD r1,r1,r13
ST r1,r0,@ua_s
JMP @ua_l
ua_d:
SUB r14,r14,r13
LD r15,r14,0
RET
ua_s:
.word 0
; ut_ide r1=slot : entry at ATAT+slot*16 = present, LBA28 sectors, model (10 words, byte-swapped pairs fixed), terminator. Every wait is bounded; a floating bus (0xFF / 0) or an ATAPI signature means no ATA drive.
ut_ide:
SHL r12,r1,4
MOVI r2,0x200
MOVHI r2,5
ADD r12,r12,r2
ST r0,r12,0
ST r0,r12,12
MOVI r10,0x1F0
MOVI r2,2
CMP r1,r2
MOVI[GE] r10,0x170
MOVI r11,0xA0
MOVI r2,1
BOOL.8 r3,r1,r2
CMP r3,r0
MOVI[NE] r11,0xB0
MOVI r4,6
ADD r2,r10,r4
OUTB r11,r2
MOVI r4,7
ADD r5,r10,r4
INB r3,r5
INB r3,r5
INB r3,r5
INB r3,r5
MOVI r6,0xFF
CMP r3,r6
RET[EQ]
CMP r3,r0
RET[EQ]
MOVI r4,0xEC
OUTB r4,r5
LA r8,200000
ui_b:
INB r3,r5
MOVI r6,0x80
BOOL.8 r7,r3,r6
CMP r7,r0
JMP[EQ] @ui_bd
SUB r8,r8,r13
JMP[NE] @ui_b
RET
ui_bd:
CMP r3,r0
RET[EQ]
MOVI r4,4
ADD r6,r10,r4
INB r7,r6
MOVI r4,5
ADD r6,r10,r4
INB r9,r6
BOOL.14 r7,r7,r9
CMP r7,r0
RET[NE]
LA r8,200000
ui_d:
INB r3,r5
MOVI r6,9
BOOL.8 r7,r3,r6
CMP r7,r0
JMP[NE] @ui_dd
SUB r8,r8,r13
JMP[NE] @ui_d
RET
ui_dd:
MOVI r6,1
BOOL.8 r7,r3,r6
CMP r7,r0
RET[NE]
MOVI r2,0
MOVHI r2,5
MOVI r8,256
ui_r:
INW r3,r10
ST r3,r2,0
ADD r2,r2,r13
SUB r8,r8,r13
JMP[NE] @ui_r
MOVI r2,0
MOVHI r2,5
LD r3,r2,60
LD r4,r2,61
SHL r4,r4,16
BOOL.14 r3,r3,r4
ST r3,r12,1
MOVI r8,0
ui_m:
MOVI r9,10
CMP r8,r9
JMP[GE] @ui_md
SHL r4,r8,1
ADD r4,r4,r2
LD r5,r4,27
LD r6,r4,28
MOVI r9,255
SHR r7,r5,8
BOOL.8 r5,r5,r9
SHL r5,r5,8
BOOL.14 r7,r7,r5
SHR r4,r6,8
BOOL.8 r6,r6,r9
SHL r6,r6,8
BOOL.14 r4,r4,r6
SHL r4,r4,16
BOOL.14 r7,r7,r4
ADD r4,r12,r8
ADD r4,r4,r13
ADD r4,r4,r13
ST r7,r4,0
ADD r8,r8,r13
JMP @ui_m
ui_md:
ST r13,r12,0
RET
; ut_tick r1=id : TSC over >= 500 ms of TICK -> MHz; refreshes the window when it is not covered
ut_tick:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@ud_id
TICK r2
LD r3,r0,@ut_t0
SUB r4,r2,r3
MOVI r5,500
CMP r4,r5
JMP[LT] @utk_ret
RDTSC r6,r0
LD r7,r0,@ut_c0
SUB r8,r6,r7
ST r8,r0,@ut_dl
MOVI r9,1000
MUL r9,r4,r9
DIVU r8,r8,r9
ST r8,r0,@ut_mhz
ST r2,r0,@ut_t0
ST r6,r0,@ut_c0
ST r6,r0,@ut_lo
RDTSC r10,r13
ST r10,r0,@ut_hi
MOVI r5,@ut_tw
MOVI r7,6
STW r6,r5,r7
ADD r8,r5,r13
MOVI r9,1
BCOPY r8,r5,r9
BSWAPM r8,0
LD r10,r8,0
ST r10,r0,@ut_be
LD r1,r0,@ud_id
CALL @wm_covered
CMP r1,r0
JMP[NE] @utk_ret
LD r1,r0,@ud_id
CALL @ut_draw
utk_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
ux_lab:
MOVI r4,#C_CY
JMP @tx_s
ux_h8:
MOVI r4,8
MOVI r5,#C_TXT
JMP @tx_h
ut_draw:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@ud_id
CALL @g_clr
LD r1,r0,@ud_id
CALL @tx_org
LD r1,r0,@ud_id
CALL @wm_wbase
LD r2,r1,#W_H
MOVI r3,22
SUB r2,r2,r3
MOVI r3,13
DIVU r2,r2,r3
ST r2,r0,@ud_rows
MOVI r1,0
MOVI r2,0
MOVI r3,@s_u0
MOVI r4,#C_YEL
CALL @tx_s
MOVI r1,0
MOVI r2,1
MOVI r3,@s_ucpu
CALL @ux_lab
MOVI r1,40
MOVI r2,1
MOVI r3,@ut_cv
MOVI r4,#C_TXT
CALL @tx_s
MOVI r1,0
MOVI r2,2
MOVI r3,@s_unm
CALL @ux_lab
MOVI r1,40
MOVI r2,2
MOVI r3,@ut_br
MOVI r4,#C_TXT
CALL @tx_s
MOVI r1,0
MOVI r2,3
MOVI r3,@s_usig
CALL @ux_lab
MOVI r1,40
MOVI r2,3
LD r3,r0,@ut_sig
CALL @ux_h8
MOVI r1,120
MOVI r2,3
MOVI r3,@s_ufam
CALL @ux_lab
MOVI r1,152
MOVI r2,3
LD r3,r0,@ut_fam
MOVI r4,#C_TXT
CALL @tx_d
MOVI r1,200
MOVI r2,3
MOVI r3,@s_umod
CALL @ux_lab
MOVI r1,232
MOVI r2,3
LD r3,r0,@ut_mod
MOVI r4,2
MOVI r5,#C_TXT
CALL @tx_h
MOVI r1,272
MOVI r2,3
MOVI r3,@s_ustp
CALL @ux_lab
MOVI r1,304
MOVI r2,3
LD r3,r0,@ut_stp
MOVI r4,1
MOVI r5,#C_TXT
CALL @tx_h
MOVI r1,0
MOVI r2,4
MOVI r3,@s_uedx
CALL @ux_lab
MOVI r1,40
MOVI r2,4
LD r3,r0,@ut_edx
CALL @ux_h8
MOVI r1,120
MOVI r2,4
MOVI r3,@s_uecx
CALL @ux_lab
MOVI r1,152
MOVI r2,4
LD r3,r0,@ut_ecx
CALL @ux_h8
MOVI r1,0
MOVI r2,5
MOVI r3,@s_utsc
CALL @ux_lab
MOVI r1,40
MOVI r2,5
LD r3,r0,@ut_hi
CALL @ux_h8
MOVI r1,112
MOVI r2,5
LD r3,r0,@ut_lo
CALL @ux_h8
MOVI r1,200
MOVI r2,5
MOVI r3,@s_ube
CALL @ux_lab
MOVI r1,232
MOVI r2,5
LD r3,r0,@ut_be
MOVI r4,8
MOVI r5,#C_YEL
CALL @tx_h
MOVI r1,0
MOVI r2,6
MOVI r3,@s_umhz
CALL @ux_lab
MOVI r1,40
MOVI r2,6
LD r3,r0,@ut_mhz
MOVI r4,#C_GRN
CALL @tx_d
MOVI r1,120
MOVI r2,6
MOVI r3,@s_uarch
CALL @ux_lab
MOVI r1,160
MOVI r2,6
MOVI r3,@s_ux86
MOVI r4,#C_GRN
CALL @tx_s
LD r5,r0,@um_lm
CMP r5,r0
JMP[EQ] @ud_nolm
MOVI r1,192
MOVI r2,6
MOVI r3,@s_ulm
MOVI r4,#C_YEL
CALL @tx_s
ud_nolm:
MOVI r1,0
MOVI r2,7
MOVI r3,@s_umem
CALL @ux_lab
MOVI r1,40
MOVI r2,7
LD r3,r0,@um_w
MOVI r4,#C_TXT
CALL @tx_d
MOVI r1,112
MOVI r2,7
MOVI r3,@s_uwd
MOVI r4,#C_DIM
CALL @tx_s
MOVI r1,160
MOVI r2,7
LD r3,r0,@um_w
SHR r3,r3,17
MOVI r4,#C_GRN
CALL @tx_d
MOVI r1,200
MOVI r2,7
MOVI r3,@s_umb
MOVI r4,#C_DIM
CALL @tx_s
MOVI r1,0
MOVI r2,12
MOVI r3,@s_uvr
CALL @ux_lab
LD r3,r0,@fb_w
LD r4,r0,@fb_h
MUL r3,r3,r4
SHR r3,r3,10
MOVI r1,40
MOVI r2,12
MOVI r4,#C_TXT
CALL @tx_d
MOVI r1,100
MOVI r2,12
MOVI r3,@s_ukb
MOVI r4,#C_DIM
CALL @tx_s
MOVI r1,136
MOVI r2,12
LD r3,r0,@fb_w
MOVI r4,#C_GRN
CALL @tx_d
MOVI r1,184
MOVI r2,12
MOVI r3,@s_uxx
MOVI r4,#C_DIM
CALL @tx_s
MOVI r1,200
MOVI r2,12
LD r3,r0,@fb_h
MOVI r4,#C_GRN
CALL @tx_d
ST r0,r0,@ud_i
ud_al:
LD r1,r0,@ud_i
MOVI r2,4
CMP r1,r2
JMP[GE] @ud_pci
SHL r2,r1,4
MOVI r3,0x200
MOVHI r3,5
ADD r2,r2,r3
ST r2,r0,@ud_e
MOVI r3,@ut_an
ADD r3,r3,r1
LD r3,r3,0
MOVI r5,8
ADD r2,r1,r5
ST r2,r0,@ud_r
MOVI r1,0
MOVI r4,#C_CY
CALL @tx_s
LD r6,r0,@ud_e
LD r5,r6,0
CMP r5,r0
JMP[NE] @ud_have
MOVI r1,104
LD r2,r0,@ud_r
MOVI r3,@s_unone
MOVI r4,#C_DIM
CALL @tx_s
JMP @ud_an
ud_have:
LD r3,r6,1
SHR r3,r3,11
MOVI r1,104
LD r2,r0,@ud_r
MOVI r4,#C_TXT
CALL @tx_d
MOVI r1,160
LD r2,r0,@ud_r
MOVI r3,@s_umb
MOVI r4,#C_DIM
CALL @tx_s
LD r6,r0,@ud_e
MOVI r5,2
ADD r3,r6,r5
MOVI r1,184
LD r2,r0,@ud_r
MOVI r4,#C_TXT
CALL @tx_s
ud_an:
LD r1,r0,@ud_i
ADD r1,r1,r13
ST r1,r0,@ud_i
JMP @ud_al
ud_pci:
MOVI r1,0
MOVI r2,13
MOVI r3,@s_upci
CALL @ux_lab
MOVI r1,40
MOVI r2,13
LD r3,r0,@pci_n
MOVI r4,#C_GRN
CALL @tx_d
ST r0,r0,@ud_i
ud_pl:
LD r6,r0,@ud_i
LD r7,r0,@pci_n
CMP r6,r7
JMP[GE] @ud_done
LD r8,r0,@ud_rows
MOVI r9,14
ADD r9,r9,r6
CMP r9,r8
JMP[GE] @ud_done
ST r9,r0,@ud_r
SHL r6,r6,2
MOVI r7,0x300
MOVHI r7,5
ADD r6,r6,r7
ST r6,r0,@ud_e
LD r3,r6,0
SHR r3,r3,8
MOVI r1,0
LD r2,r0,@ud_r
MOVI r4,2
MOVI r5,#C_DIM
CALL @tx_h
LD r6,r0,@ud_e
LD r3,r6,0
SHR r3,r3,3
MOVI r5,31
BOOL.8 r3,r3,r5
MOVI r1,24
LD r2,r0,@ud_r
MOVI r4,2
MOVI r5,#C_DIM
CALL @tx_h
LD r6,r0,@ud_e
LD r3,r6,0
MOVI r5,7
BOOL.8 r3,r3,r5
MOVI r1,48
LD r2,r0,@ud_r
MOVI r4,1
MOVI r5,#C_DIM
CALL @tx_h
LD r6,r0,@ud_e
LD r3,r6,1
SHR r3,r3,16
MOVI r1,72
LD r2,r0,@ud_r
MOVI r4,4
MOVI r5,#C_TXT
CALL @tx_h
LD r6,r0,@ud_e
LD r3,r6,1
MOVI r5,0xFFFF
BOOL.8 r3,r3,r5
MOVI r1,112
LD r2,r0,@ud_r
MOVI r4,4
MOVI r5,#C_TXT
CALL @tx_h
LD r6,r0,@ud_e
LD r3,r6,2
SHR r3,r3,24
MOVI r1,160
LD r2,r0,@ud_r
MOVI r4,2
MOVI r5,#C_YEL
CALL @tx_h
LD r6,r0,@ud_e
LD r3,r6,2
SHR r3,r3,16
MOVI r5,255
BOOL.8 r3,r3,r5
MOVI r1,184
LD r2,r0,@ud_r
MOVI r4,2
MOVI r5,#C_YEL
CALL @tx_h
LD r1,r0,@ud_i
ADD r1,r1,r13
ST r1,r0,@ud_i
JMP @ud_pl
MOVI r1,0
MOVI r2,16
MOVI r3,@s_udbg
MOVI r4,#C_YEL
CALL @tx_s
ud_done:
SUB r14,r14,r13
LD r15,r14,0
RET
ud_id:
.word 0
ud_rows:
.word 0
ud_i:
.word 0
ud_e:
.word 0
ud_r:
.word 0
ut_cv:
.word 0,0,0,0
ut_br:
.word 0,0,0,0,0,0,0,0,0,0,0,0,0
ut_sig:
.word 0
ut_ecx:
.word 0
ut_edx:
.word 0
ut_fam:
.word 0
ut_mod:
.word 0
ut_stp:
.word 0
ut_t0:
.word 0
ut_c0:
.word 0
ut_dl:
.word 0
ut_mhz:
.word 0
ut_hi:
.word 0
ut_lo:
.word 0
ut_be:
.word 0
ut_tw:
.word 0,0
t_util:
.str "SYSTEM"
ut_an:
.word @s_ua0,@s_ua1,@s_ua2,@s_ua3
s_u0:
.str "SYSTEM UTILITIES"
s_udbg:
.str "[3] DEBUG"
s_ucpu:
.str "CPU"
s_unm:
.str "NAME"
s_usig:
.str "SIG"
s_ufam:
.str "FAM"
s_umod:
.str "MOD"
s_ustp:
.str "STP"
s_uedx:
.str "EDX"
s_uecx:
.str "ECX"
s_utsc:
.str "TSC"
s_ube:
.str "BE"
s_umhz:
.str "MHZ"
s_ua0:
.str "ATA 0 M"
s_ua1:
.str "ATA 0 S"
s_ua2:
.str "ATA 1 M"
s_ua3:
.str "ATA 1 S"
s_unone:
.str "NONE"
s_umb:
.str "MB"
s_upci:
.str "PCI"
s_uarch:
.str "ARCH"
s_ux86:
.str "X86"
s_ulm:
.str "+LM"
s_umem:
.str "MEM"
s_uwd:
.str "WORDS"
s_uvr:
.str "VRAM"
s_ukb:
.str "KB"
s_uxx:
.str "x"
; ====================== SIERPINSKI (exact rule 90, cyclic edges, VRAM row cache) ======================
; State is global (one lattice window at a time). Cells are class-6 (XOR) NaN16 words, payload 1 = fire. Row n+1 = BOOL.6(left,right) with wrap-around edges.
; Both end cells of every new row are read back with LDN; a class other than 6 (a bad head) reseeds the lattice. Rows live in offscreen VRAM (ring of LSRD rows, stride fb_w) and are blitted with FBCOPY.
; Time flows UP (HTML reference): the stage starts blank (#311610), generation 1 enters at the bottom and every step scrolls the body up one pixel row; the seed row itself is never drawn.
.equ LSLIM 2000000
.equ LSRD 768
; lat_sync r1=id : load body geometry, reseed when the cell width changed
lat_sync:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@ls_id
CALL @wm_wbase
ST r1,r0,@ls_wb
LD r2,r1,#W_W
MOVI r3,4
SUB r2,r2,r3
ST r2,r0,@ls_bw
LD r3,r1,#W_H
MOVI r4,20
SUB r3,r3,r4
ST r3,r0,@ls_bh
LD r6,r1,#W_X
ADD r6,r6,r13
ADD r6,r6,r13
LD r7,r1,#W_Y
MOVI r8,18
ADD r7,r7,r8
LD r9,r0,@fb_w
MUL r7,r7,r9
ADD r7,r7,r6
LD r8,r0,@fb_scene_offset
ADD r7,r7,r8
ST r7,r0,@ls_a
LD r4,r0,@ls_w
CMP r4,r2
JMP[EQ] @lsy_ok
ADD r1,r2,r0
CALL @lat_reset
lsy_ok:
SUB r14,r14,r13
LD r15,r14,0
RET
; lat_reset r1=cells : clear both row arrays, seed the centre cell, paint row 0, n=1
lat_reset:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@ls_w
ST r0,r0,@ls_n
LD r2,r0,@fb_w
LD r3,r0,@fb_h
MUL r2,r2,r3
; Preserve the second framebuffer page for the staged desktop.
LD r5,r0,@wm_batch_enabled
CMP r5,r0
JMP[EQ] @lrs_cache_base
MOVI r5,640
LD r6,r0,@fb_w
CMP r6,r5
JMP[LT] @lrs_cache_base
LA r5,0x100000
CMP r2,r5
JMP[GT] @lrs_cache_base
SHL r2,r2,1
lrs_cache_base:
ST r2,r0,@ls_oc
LA r4,#LSLIM
MOVI r5,0
CMP r2,r4
JMP[GE] @lrs_rd
SUB r5,r4,r2
LD r6,r0,@fb_w
DIVU r5,r5,r6
MOVI r6,#LSRD
CMP r5,r6
JMP[LE] @lrs_rd
ADD r5,r6,r0
lrs_rd:
ST r5,r0,@ls_rd
MOVI r2,0
MOVHI r2,16
ST r2,r0,@ls_pa
MOVI r3,4096
ADD r3,r2,r3
ST r3,r0,@ls_pb
MOVI r6,6
MOVI r4,0
lrs_c:
CMP r4,r1
JMP[GE] @lrs_cd
ADD r5,r2,r4
STW r0,r5,r6
ADD r5,r3,r4
STW r0,r5,r6
ADD r4,r4,r13
JMP @lrs_c
lrs_cd:
SHR r4,r1,1
ADD r5,r2,r4
STW r13,r5,r6
SUB r14,r14,r13
LD r15,r14,0
RET
; lat_paint : paint the cell row ls_pa into cache row (ls_n mod ls_rd) as idle fill + fire runs (leaf)
lat_paint:
LD r2,r0,@ls_rd
CMP r2,r0
RET[EQ]
LD r1,r0,@ls_n
MODU r1,r1,r2
LD r3,r0,@fb_w
MUL r1,r1,r3
LD r4,r0,@ls_oc
ADD r1,r1,r4
LD r5,r0,@ls_w
MOVI r6,17
FBFILL r5,r1,r6
LD r7,r0,@ls_pa
MOVI r8,0
MOVI r6,16
lp_x:
CMP r8,r5
RET[GE]
ADD r9,r7,r8
LD r10,r9,0
CMP r10,r0
JMP[NE] @lp_run
ADD r8,r8,r13
JMP @lp_x
lp_run:
ADD r11,r8,r0
lp_e:
ADD r8,r8,r13
CMP r8,r5
JMP[GE] @lp_f
ADD r9,r7,r8
LD r10,r9,0
CMP r10,r0
JMP[NE] @lp_e
lp_f:
SUB r12,r8,r11
ADD r2,r1,r11
FBFILL r12,r2,r6
JMP @lp_x
; lat_step : next = rule 90 of cur (cyclic), swap, verify class, paint, n+1
lat_step:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@ls_pa
LD r2,r0,@ls_pb
LD r3,r0,@ls_w
MOVI r12,6
MOVI r4,0
lst_x:
CMP r4,r3
JMP[GE] @lst_d
SUB r5,r4,r13
CMP r4,r0
SUB[EQ] r5,r3,r13
ADD r6,r4,r13
CMP r6,r3
MOVI[EQ] r6,0
ADD r5,r1,r5
LD r7,r5,0
ADD r6,r1,r6
LD r9,r6,0
BOOL.6 r7,r7,r9
ADD r8,r2,r4
STW r7,r8,r12
ADD r4,r4,r13
JMP @lst_x
lst_d:
ST r2,r0,@ls_pa
ST r1,r0,@ls_pb
MOVI r6,6
LDN r5,r2,0
CMP r5,r6
JMP[NE] @lst_bad
LD r3,r0,@ls_w
ADD r3,r3,r2
SUB r3,r3,r13
LDN r5,r3,0
CMP r5,r6
JMP[NE] @lst_bad
CALL @lat_paint
LD r1,r0,@ls_n
ADD r1,r1,r13
ST r1,r0,@ls_n
JMP @lst_ret
lst_bad:
LD r1,r0,@ls_w
CALL @lat_reset
lst_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
; lat_put r1=generated row, r2=screen row of the body : blit one cached row (leaf; idle fill when the row left the ring)
lat_put:
LD r3,r0,@ls_n
SUB r3,r3,r1
LD r4,r0,@ls_rd
CMP r3,r4
JMP[GT] @lpu_idle
CMP r4,r0
JMP[EQ] @lpu_idle
MODU r3,r1,r4
LD r4,r0,@fb_w
MUL r3,r3,r4
LD r5,r0,@ls_oc
ADD r3,r3,r5
MUL r6,r2,r4
LD r7,r0,@ls_a
ADD r6,r6,r7
LD r8,r0,@ls_bw
FBCOPY r8,r6,r3
RET
lpu_idle:
LD r4,r0,@fb_w
MUL r6,r2,r4
LD r7,r0,@ls_a
ADD r6,r6,r7
LD r8,r0,@ls_bw
MOVI r9,17
FBFILL r8,r6,r9
RET
lat_draw:
ST r15,r14,0
ADD r14,r14,r13
CALL @lat_sync
ST r0,r0,@ld_r
ld_loop:
LD r2,r0,@ld_r
LD r3,r0,@ls_bh
CMP r2,r3
JMP[GE] @ld_done
LD r4,r0,@ls_n
ADD r1,r2,r4
CMP r1,r3
JMP[LT] @ld_blank
SUB r1,r1,r3
CALL @lat_put
JMP @ld_next
ld_blank:
LD r5,r0,@fb_w
MUL r6,r2,r5
LD r7,r0,@ls_a
ADD r6,r6,r7
LD r8,r0,@ls_bw
MOVI r9,20
FBFILL r8,r6,r9
ld_next:
LD r2,r0,@ld_r
ADD r2,r2,r13
ST r2,r0,@ld_r
JMP @ld_loop
ld_done:
SUB r14,r14,r13
LD r15,r14,0
RET
ld_f:
.word 0
ld_r:
.word 0
; lat_tick r1=id : HTML pacing, 120 rows/s (speed 2 x 60 fps) from TICK ms, at most 16 rows per call, one lat_one per due row
lat_tick:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@ls_id
TICK r2
LD r3,r0,@lp_last
ST r2,r0,@lp_last
CMP r3,r0
JMP[NE] @ltk_sub
ADD r3,r2,r0
ltk_sub:
SUB r4,r2,r3
MOVI r5,250
CMP r4,r5
JMP[LE] @ltk_dt
ADD r4,r5,r0
ltk_dt:
MOVI r5,120
MUL r4,r4,r5
LD r6,r0,@lp_acc
ADD r4,r4,r6
MOVI r5,1000
DIVU r6,r4,r5
MODU r4,r4,r5
ST r4,r0,@lp_acc
MOVI r5,16
CMP r6,r5
JMP[LE] @ltk_cap
ADD r6,r5,r0
ltk_cap:
ST r6,r0,@lp_cnt
ltk_loop:
LD r6,r0,@lp_cnt
CMP r6,r0
JMP[EQ] @ltk_end
SUB r6,r6,r13
ST r6,r0,@lp_cnt
CALL @lat_one
JMP @ltk_loop
ltk_end:
SUB r14,r14,r13
LD r15,r14,0
RET
lp_last:
.word 0
lp_acc:
.word 0
lp_cnt:
.word 0
; lat_one : advance one row (always, so history stays exact); touch the screen only when the window is not covered; rows enter at the bottom and everything scrolls up one pixel row per row (HTML copyWithin)
lat_one:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@ls_id
CALL @lat_sync
LD r1,r0,@ls_n
ST r1,r0,@lt_n0
CALL @lat_step
LD r1,r0,@ls_id
CALL @wm_covered
CMP r1,r0
JMP[NE] @lt_done
lt_scroll:
LD r10,r0,@ls_a
LD r9,r0,@fb_w
LD r12,r0,@ls_bw
MOVI r11,1
lt_sl:
LD r2,r0,@ls_bh
CMP r11,r2
JMP[GE] @lt_sd
MUL r8,r11,r9
ADD r8,r10,r8
SUB r7,r11,r13
MUL r7,r7,r9
ADD r7,r10,r7
FBCOPY r12,r7,r8
ADD r11,r11,r13
JMP @lt_sl
lt_sd:
LD r1,r0,@lt_n0
LD r2,r0,@ls_bh
SUB r2,r2,r13
CALL @lat_put
lt_done:
SUB r14,r14,r13
LD r15,r14,0
RET
lt_n0:
.word 0
ls_id:
.word 0
ls_wb:
.word 0
ls_w:
.word 0
ls_n:
.word 0
ls_rd:
.word 0
ls_oc:
.word 0
ls_pa:
.word 0
ls_pb:
.word 0
ls_bw:
.word 0
ls_bh:
.word 0
ls_a:
.word 0
; ====================== MONITOR (double-endian timer) ======================
; Forward face T, reverse face FFFFFFFF-T; lamps show the low 16 bits of each.
mon_tick:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@mt_id
CALL @wm_covered
CMP r1,r0
JMP[NE] @mt_done
LD r1,r0,@mt_id
CALL @mon_draw
mt_done:
SUB r14,r14,r13
LD r15,r14,0
RET
mt_id:
.word 0
mon_draw:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@md_id
CALL @g_clr
LD r1,r0,@md_id
CALL @wm_wbase
ST r1,r0,@md_wb
LD r5,r1,#W_X
MOVI r6,8
ADD r5,r5,r6
ST r5,r0,@md_x
LD r5,r1,#W_Y
MOVI r6,22
ADD r5,r5,r6
ST r5,r0,@md_y
TICK r3
ST r3,r0,@md_t
LD r1,r0,@md_x
LD r2,r0,@md_y
MOVI r3,@s_fwd
MOVI r4,#C_TXT
CALL @fb_text7
LD r1,r0,@md_x
MOVI r5,32
ADD r1,r1,r5
LD r2,r0,@md_y
LD r3,r0,@md_t
MOVI r4,8
MOVI r5,#C_TXT
CALL @wm_puthex
LD r1,r0,@md_x
LD r2,r0,@md_y
MOVI r5,13
ADD r2,r2,r5
MOVI r3,@s_rev
MOVI r4,#C_TXT
CALL @fb_text7
LD r3,r0,@md_t
MOVI r4,0
SUB r3,r4,r3
SUB r3,r3,r13
LD r1,r0,@md_x
MOVI r5,32
ADD r1,r1,r5
LD r2,r0,@md_y
MOVI r5,13
ADD r2,r2,r5
MOVI r4,8
MOVI r5,#C_YEL
CALL @wm_puthex
LD r1,r0,@md_x
LD r2,r0,@md_y
MOVI r5,26
ADD r2,r2,r5
MOVI r3,@s_win
MOVI r4,#C_TXT
CALL @fb_text7
LD r3,r0,@wm_zn
LD r1,r0,@md_x
MOVI r5,32
ADD r1,r1,r5
LD r2,r0,@md_y
MOVI r5,26
ADD r2,r2,r5
MOVI r4,1
MOVI r5,#C_TXT
CALL @wm_puthex
LD r3,r0,@md_t
MOVI r4,32
LD r5,r0,@md_y
MOVI r6,43
ADD r5,r5,r6
CALL @mon_lamps
LD r3,r0,@md_t
MOVI r4,0
SUB r3,r4,r3
SUB r3,r3,r13
LD r5,r0,@md_y
MOVI r6,55
ADD r5,r5,r6
CALL @mon_lamps
SUB r14,r14,r13
LD r15,r14,0
RET
md_id:
.word 0
md_wb:
.word 0
md_x:
.word 0
md_y:
.word 0
md_t:
.word 0
s_fwd:
.str "FWD"
s_rev:
.str "REV"
s_win:
.str "WIN"
; mon_lamps: r3=value r5=y ; 16 lamps, bit 15 at the left, on=10 off=8
mon_lamps:
ST r15,r14,0
ADD r14,r14,r13
ST r3,r0,@ml_v
ST r5,r0,@ml_y
MOVI r10,0
ml_loop:
MOVI r2,16
CMP r10,r2
JMP[GE] @ml_done
LD r3,r0,@ml_v
BOOL.8 r4,r3,r13
SHR r3,r3,1
ST r3,r0,@ml_v
MOVI r5,#C_BLUR
CMP r4,r0
JMP[EQ] @ml_c
MOVI r5,10
ml_c:
ST r5,r0,@ml_col
MOVI r1,15
SUB r1,r1,r10
MOVI r6,14
MUL r1,r1,r6
LD r6,r0,@md_x
ADD r1,r1,r6
LD r2,r0,@ml_y
MOVI r3,11
MOVI r4,9
LD r5,r0,@ml_col
CALL @wm_rect
ADD r10,r10,r13
JMP @ml_loop
ml_done:
SUB r14,r14,r13
LD r15,r14,0
RET
ml_v:
.word 0
ml_y:
.word 0
ml_col:
.word 0
; ====================== HEX VIEWER ======================
; A0 = base word address. Two columns of AAAA PPPPPPPP (address, payload).
hex_init:
ST r15,r14,0
ADD r14,r14,r13
CALL @wm_wbase
MOVI r2,512
ST r2,r1,#W_A0
SUB r14,r14,r13
LD r15,r14,0
RET
hex_draw:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@hd_id
CALL @g_clr
LD r1,r0,@hd_id
CALL @wm_wbase
ST r1,r0,@hd_wb
CALL @hex_geom
ST r0,r0,@hd_r
hd_row:
LD r2,r0,@hd_r
LD r3,r0,@hd_rows
CMP r2,r3
JMP[GE] @hd_done
ST r0,r0,@hd_c
hd_col:
LD r5,r0,@hd_c
LD r6,r0,@hd_cols
CMP r5,r6
JMP[GE] @hd_nextrow
LD r4,r0,@hd_wb
LD r2,r0,@hd_r
LD r6,r0,@hd_cols
MUL r2,r2,r6
ADD r2,r2,r5
LD r3,r4,#W_A0
ADD r2,r2,r3
MOVI r3,0x7FFF
BOOL.8 r2,r2,r3
ST r2,r0,@hd_a
LD r3,r2,0
ST r3,r0,@hd_p
MOVI r6,112
MUL r6,r5,r6
LD r1,r4,#W_X
MOVI r7,6
ADD r1,r1,r7
ADD r1,r1,r6
ST r1,r0,@hd_x
LD r2,r0,@hd_r
MOVI r7,13
MUL r2,r2,r7
LD r8,r4,#W_Y
MOVI r7,18
ADD r8,r8,r7
ADD r2,r2,r8
ST r2,r0,@hd_y
LD r3,r0,@hd_a
MOVI r4,4
MOVI r5,11
CALL @wm_puthex
LD r1,r0,@hd_x
MOVI r7,40
ADD r1,r1,r7
LD r2,r0,@hd_y
LD r3,r0,@hd_p
MOVI r4,8
MOVI r5,#C_TXT
CALL @wm_puthex
LD r5,r0,@hd_c
ADD r5,r5,r13
ST r5,r0,@hd_c
JMP @hd_col
hd_nextrow:
LD r2,r0,@hd_r
ADD r2,r2,r13
ST r2,r0,@hd_r
JMP @hd_row
hd_done:
SUB r14,r14,r13
LD r15,r14,0
RET
; hex_geom: r1=window record -> hd_cols = (W-4)/112 (1..8), hd_rows = (H-20)/13. Clobbers r2,r3 only.
hex_geom:
LD r2,r1,#W_W
MOVI r3,4
SUB r2,r2,r3
MOVI r3,112
DIVU r2,r2,r3
CMP r2,r0
JMP[NE] @hg_a
MOVI r2,1
hg_a:
MOVI r3,8
CMP r2,r3
JMP[LE] @hg_b
ADD r2,r3,r0
hg_b:
ST r2,r0,@hd_cols
LD r2,r1,#W_H
MOVI r3,20
SUB r2,r2,r3
MOVI r3,13
DIVU r2,r2,r3
ST r2,r0,@hd_rows
RET
hd_cols:
.word 0
hd_id:
.word 0
hd_wb:
.word 0
hd_rows:
.word 0
hd_r:
.word 0
hd_c:
.word 0
hd_a:
.word 0
hd_p:
.word 0
hd_x:
.word 0
hd_y:
.word 0
; hex_key: r1=id r3=key. Up/Down one row, Left/Right/PgUp/PgDn a page.
hex_key:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@hk_id
ST r3,r0,@hk_k
CALL @wm_wbase
CALL @hex_geom
LD r2,r0,@hd_cols
LD r5,r0,@hd_rows
MUL r5,r5,r2
LD r4,r1,#W_A0
LD r3,r0,@hk_k
MOVI r6,0x110
CMP r3,r6
JMP[EQ] @hk_up
MOVI r6,0x111
CMP r3,r6
JMP[EQ] @hk_dn
MOVI r6,0x112
CMP r3,r6
JMP[EQ] @hk_pu
MOVI r6,0x116
CMP r3,r6
JMP[EQ] @hk_pu
MOVI r6,0x113
CMP r3,r6
JMP[EQ] @hk_pd
MOVI r6,0x117
CMP r3,r6
JMP[EQ] @hk_pd
JMP @hk_ret
hk_up:
SUB r4,r4,r2
JMP @hk_set
hk_dn:
ADD r4,r4,r2
JMP @hk_set
hk_pu:
SUB r4,r4,r5
JMP @hk_set
hk_pd:
ADD r4,r4,r5
hk_set:
MOVI r6,0x7FFF
BOOL.8 r4,r4,r6
ST r4,r1,#W_A0
LD r1,r0,@hk_id
CALL @hex_draw
hk_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
hk_id:
.word 0
hk_k:
.word 0

; ====================== BROWSER WINDOW (kind 7) ======================
; Static service tabs; live TCP/Gopher sessions arrive after the TCP stack.
t_br:
.str "BROWSER"
t_dbg:
.str "NANDBG"
br_tabs:
.str "BROWSER 1 CHINET 2 TELEHACK 3 PROLINE 4 SDF\n5 FLOODGAP 6 FIDONET 7 ETERNAL-SEPT\n"
br_status:
.str "NET: ARP IP ICMP UDP DNS LIVE; TCP/TLS PENDING\n"
br_p0:
.str "\nCHINET\nTELNET chinet.com:23\nFirst public-access UNIX system, 1982.\n"
br_p1:
.str "\nTELEHACK\ntelnet telehack.com:23\n26,600+ simulated hosts, circa 1985-1990.\n"
br_p2:
.str "\nPROLINE BBS\ntelnet prolinebbs.dyndns.org:23\nApple IIgs BBS, contemporary + historical Usenet.\n"
br_p3:
.str "\nSDF.ORG\ntelnet sdf.org:23\nPublic-access UNIX since 1987.\n"
br_p4:
.str "\nFLOODGAP GOPHER\ngopher gopher.floodgap.com:70\nTCP + Gopher pending.\n"
br_p5:
.str "\nFIDONET\ntelnet fidonet.org:23\nStore-and-forward mail network, 1984.\n"
br_p6:
.str "\nETERNAL SEPTEMBER\ntelnet eternal-september.org:23\nUsenet access; never September again.\n"
br_pages:
.word @br_p0,@br_p1,@br_p2,@br_p3,@br_p4,@br_p5,@br_p6
br_id:
.word 0
br_tab:
.word 0
br_clear:
ST r15,r0,@bc_ret
LD r1,r0,@br_id
CALL @wm_vbuf
MOVI r2,0
MOVI r3,8192
BFILL r1,r2,r3
LD r1,r0,@br_id
CALL @wm_wbase
ST r0,r1,#W_A2
ST r0,r1,#W_A3
LD r15,r0,@bc_ret
RET
br_show:
ST r15,r0,@bs_ret
CALL @br_clear
LD r1,r0,@br_id
MOVI r2,@br_tabs
CALL @vc_puts
LD r1,r0,@br_id
MOVI r2,@br_status
CALL @vc_puts
LD r1,r0,@br_tab
SHL r1,r1,2
MOVI r2,@br_pages
ADD r1,r1,r2
LD r2,r1,0
LD r1,r0,@br_id
CALL @vc_puts
LD r1,r0,@br_id
CALL @term_draw
LD r15,r0,@bs_ret
RET
br_init:
ST r15,r0,@bi_ret
ST r1,r0,@br_id
MOVI r1,66
PUTC r1
MOVI r1,82
PUTC r1
CALL @term_fit
MOVI r1,0
ST r1,r0,@br_tab
CALL @br_show
LD r15,r0,@bi_ret
RET
br_draw:
ST r15,r0,@bd2_ret
ST r1,r0,@br_id
CALL @br_show
LD r15,r0,@bd2_ret
RET
br_key:
ST r15,r0,@bk_ret
ST r1,r0,@br_id
MOVI r4,49
CMP r3,r4
JMP[LT] @bk_done
MOVI r4,55
CMP r3,r4
JMP[GT] @bk_done
MOVI r4,49
SUB r3,r3,r4
ST r3,r0,@br_tab
CALL @br_show
bk_done:
LD r15,r0,@bk_ret
RET
bc_ret:
.word 0
bs_ret:
.word 0
bi_ret:
.word 0
bd2_ret:
.word 0
bk_ret:
.word 0
; ================================================================== FILESYSTEM
; Path-addressed RAM filesystem (nfs2.nas) and terminal file commands.
; Commands are full-line: ls, pwd, cat PATH, cc PATH, run PATH, rm PATH,
; mkdir PATH, write PATH, edit PATH. The C editor adds .save.
.equ FNB    10640000
.equ INB    10641000
.equ INB_MAX 1024
.equ FNPATH 10640400
.equ FIPB   10644000
.equ EXB    10680000
.equ FXEND  10760000
.equ EXP_BUF 2670000

; fs_readline: copy the current terminal input line (after "> ") into FNB
fs_readline:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@tk_id
CALL @wm_wbase
LD r5,r1,#W_A3
ST r5,r0,@fs_row
LD r6,r1,#W_A2
ST r6,r0,@fs_col
LD r1,r0,@tk_id
CALL @wm_vbuf
ST r1,r0,@fs_base
LD r5,r0,@fs_row
MOVI r6,#VCW
MUL r5,r5,r6
LD r7,r0,@fs_pcol
ADD r5,r5,r7
LD r9,r0,@fs_rprompt
ADD r5,r5,r9
ST r5,r0,@fs_start
LD r6,r0,@fs_col
LD r7,r0,@fs_pcol
LD r9,r0,@fs_rprompt
ADD r7,r7,r9
SUB r6,r6,r7
CMP r6,r0
JMP[GE] @fs_rl_ok
MOVI r6,0
fs_rl_ok:
ST r6,r0,@fs_n
LD r3,r0,@fs_base
LD r5,r0,@fs_start
ADD r3,r3,r5
LA r8,#FNB
LD r6,r0,@fs_n
fs_rl_l:
CMP r6,r0
JMP[EQ] @fs_rl_d
LD r4,r3,0
STB r4,r8,0
ADD r3,r3,r13
ADD r8,r8,r13
SUB r6,r6,r13
JMP @fs_rl_l
fs_rl_d:
STB r0,r8,0
LD r1,r0,@fs_n
SUB r14,r14,r13
LD r15,r14,0
RET

; fs_stdin_store: queue the line fs_readline just copied into FNB.  A stdin
; line keeps its newline (cat/read see a terminated record); an empty line
; queues a zero-length record which nfd_read turns into EOF.
fs_stdin_store:
ST r15,r14,0
ADD r14,r14,r13
LD r6,r0,@fs_n
LA r4,#FNB
LA r5,#INB
MOVI r7,0
fs_ss_l:
CMP r7,r6
JMP[GE] @fs_ss_done
LDB r1,r4,0
STB r1,r5,0
ADD r4,r4,r13
ADD r5,r5,r13
ADD r7,r7,r13
JMP @fs_ss_l
fs_ss_done:
CMP r6,r0
JMP[EQ] @fs_ss_empty
MOVI r1,10
STB r1,r5,0
ADD r5,r5,r13
ADD r6,r6,r13
fs_ss_empty:
STB r0,r5,0
ST r6,r0,@g_stdin_len
ST r0,r0,@g_stdin_pos
MOVI r1,1
ST r1,r0,@g_stdin_ready
ST r0,r0,@g_stdin_eof
SUB r14,r14,r13
LD r15,r14,0
RET

; fs_prefix: r1=byte text, r2=packed .str -> 1 if the string is a prefix
fs_prefix:
SHL r2,r2,2
fs_pf_l:
LDB r4,r2,0
CMP r4,r0
JMP[EQ] @fs_pf_y
LDB r3,r1,0
CMP r3,r4
JMP[NE] @fs_pf_n
ADD r1,r1,r13
ADD r2,r2,r13
JMP @fs_pf_l
fs_pf_y:
MOVI r1,1
RET
fs_pf_n:
MOVI r1,0
RET

; fs_dispatch: command line in FNB -> r1=1 handled
fs_dispatch:
ST r15,r14,0
ADD r14,r14,r13
LA r1,#FNB
LA r2,@fs_s_debug
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_debug
LA r1,#FNB
LA r2,@fs_s_cc
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_cc
LA r1,#FNB
LA r2,@fs_s_run
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_run
LA r1,#FNB
LA r2,@fs_s_cat
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_cat
LA r1,#FNB
LA r2,@fs_s_write
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_write
LA r1,#FNB
LA r2,@fs_s_edit
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_edit
LA r1,#FNB
LA r2,@fs_s_mkdir
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_mkdir
LA r1,#FNB
LA r2,@fs_s_rmdir
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_rmdir
LA r1,#FNB
LA r2,@fs_s_truncate
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_truncate
LA r1,#FNB
LA r2,@fs_s_stat
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_stat
LA r1,#FNB
LA r2,@fs_s_rm
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_rm
LA r1,#FNB
LA r2,@fs_s_execbig
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_execbig
LA r1,#FNB
LA r2,@fs_s_alloc
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_alloc
LA r1,#FNB
LA r2,@fs_s_mem
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_mem
LA r1,#FNB
LA r2,@fs_s_ls
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_ls
LA r1,#FNB
LA r2,@fs_s_pwd
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_pwd
LA r1,#FNB
LA r2,@fs_s_help
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_help
LA r1,#FNB
LA r2,@fs_s_exit
CALL @fs_prefix
CMP r1,r0
JMP[NE] @fs_d_exit
MOVI r1,0
JMP @fs_disp_d
fs_d_debug:
MOVI r1,#DBG_KIND
CALL @gui_open_new
JMP @fs_disp_y
fs_d_cc:
LA r1,#FNB
ADDI r1,r1,3
CALL @fs_cc
JMP @fs_disp_y
fs_d_run:
LA r1,#FNB
ADDI r1,r1,4
CALL @fs_cc
JMP @fs_disp_y
fs_d_cat:
; Load through the NANIX native POSIX service, not a private NFS walk.
LA r1,#FNB
ADDI r1,r1,4
CALL @fs_skipsp
LA r2,#EXB
MOVI r3,4095
CALL @bare_fs_load
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[EQ] @fs_cat_nf
LD r2,r0,@tk_id
ST r1,r0,@fs_left
LA r3,#EXB
ST r3,r0,@fs_ptr
ADD r3,r3,r1
STB r0,r3,0
fs_cat_l:
LD r2,r0,@fs_left
CMP r2,r0
JMP[EQ] @fs_cat_e
LD r1,r0,@fs_ptr
LDB r2,r1,0
ADD r1,r1,r13
ST r1,r0,@fs_ptr
LD r1,r0,@fs_left
SUB r1,r1,r13
ST r1,r0,@fs_left
LD r1,r0,@tk_id
CALL @vc_putc
JMP @fs_cat_l
fs_cat_nf:
LD r1,r0,@tk_id
MOVI r2,@fs_s_nofile
CALL @vc_puts
fs_cat_e:
LD r1,r0,@tk_id
MOVI r2,@fs_s_nl
CALL @vc_puts
JMP @fs_disp_y
fs_d_write:
; write PATH TEXT stores immediately; write PATH opens the editor.
LA r1,#FNB
ADDI r1,r1,6
CALL @fs_skipsp
ST r1,r0,@fs_pathp
ADD r3,r1,r0
fs_w_scan:
LDB r2,r3,0
CMP r2,r0
JMP[EQ] @fs_w_editor
MOVI r4,32
CMP r2,r4
JMP[EQ] @fs_w_split
ADD r3,r3,r13
JMP @fs_w_scan
fs_w_split:
STB r0,r3,0
ADD r1,r3,r13
CALL @fs_skipsp
ST r1,r0,@fs_textp
CALL @fs_strlen
ST r1,r0,@fs_textlen
; bare_fs_save -> nfs_write takes a word-aligned source pointer.
LD r1,r0,@fs_textp
LA r2,#EXB
LD r3,r0,@fs_textlen
fs_w_copy:
CMP r3,r0
JMP[EQ] @fs_w_copied
LDB r4,r1,0
STB r4,r2,0
ADD r1,r1,r13
ADD r2,r2,r13
SUB r3,r3,r13
JMP @fs_w_copy
fs_w_copied:
LD r1,r0,@fs_pathp
LA r2,#EXB
LD r3,r0,@fs_textlen
CALL @bare_fs_save
CMP r1,r0
JMP[EQ] @fs_w_err
LD r1,r0,@tk_id
MOVI r2,@fs_s_saved
CALL @vc_puts
JMP @fs_disp_y
fs_w_err:
LD r1,r0,@tk_id
MOVI r2,@fs_s_error
CALL @vc_puts
JMP @fs_disp_y
fs_w_editor:
LD r1,r0,@fs_pathp
CALL @fs_write
JMP @fs_disp_y
fs_d_edit:
LA r1,#FNB
ADDI r1,r1,5
CALL @fs_edit
JMP @fs_disp_y
fs_d_mkdir:
LA r1,#FNB
ADDI r1,r1,6
CALL @fs_skipsp
CALL @bare_fs_mkdir
CMP r1,r0
JMP[NE] @fs_mk_err
LD r1,r0,@tk_id
MOVI r2,@fs_s_made
CALL @vc_puts
JMP @fs_disp_y
fs_mk_err:
LD r1,r0,@tk_id
MOVI r2,@fs_s_error
CALL @vc_puts
JMP @fs_disp_y
fs_d_rmdir:
LA r1,#FNB
ADDI r1,r1,6
CALL @fs_skipsp
CALL @bare_fs_rmdir
CMP r1,r0
JMP[NE] @fs_rmd_err
LD r1,r0,@tk_id
MOVI r2,@fs_s_gone
CALL @vc_puts
JMP @fs_disp_y
fs_rmd_err:
LD r1,r0,@tk_id
MOVI r2,@fs_s_error
CALL @vc_puts
JMP @fs_disp_y
fs_d_rm:
LA r1,#FNB
ADDI r1,r1,3
CALL @fs_skipsp
CALL @bare_fs_remove
CMP r1,r0
JMP[NE] @fs_rm_err
LD r1,r0,@tk_id
MOVI r2,@fs_s_gone
CALL @vc_puts
JMP @fs_disp_y
fs_rm_err:
LD r1,r0,@tk_id
MOVI r2,@fs_s_error
CALL @vc_puts
JMP @fs_disp_y
fs_d_stat:
LA r1,#FNB
ADDI r1,r1,5
CALL @fs_skipsp
LA r2,@fs_statbuf
CALL @bare_fs_stat
CMP r1,r0
JMP[NE] @fs_stat_err
LD r1,r0,@fs_statbuf
CMP r1,r0
JMP[EQ] @fs_stat_file
MOVI r2,@fs_s_dir
JMP @fs_stat_typ
fs_stat_file:
MOVI r2,@fs_s_file
fs_stat_typ:
LD r1,r0,@tk_id
CALL @vc_puts
LD r1,r0,@tk_id
MOVI r2,@fs_s_size
CALL @vc_puts
LA r1,@fs_statbuf
ADD r1,r1,r13
LD r5,r1,0
CALL @fs_putdec
LD r1,r0,@tk_id
MOVI r2,@fs_s_mode
CALL @vc_puts
LA r1,@fs_statbuf
MOVI r2,2
ADD r1,r1,r2
LD r5,r1,0
CALL @fs_putdec
LD r1,r0,@tk_id
MOVI r2,10
CALL @vc_putc
JMP @fs_disp_y
fs_stat_err:
LD r1,r0,@tk_id
MOVI r2,@fs_s_error
CALL @vc_puts
JMP @fs_disp_y
fs_d_truncate:
LA r1,#FNB
ADDI r1,r1,9
CALL @fs_skipsp
ST r1,r0,@fs_pathp
ADD r3,r1,r0
fs_tr_scan:
LDB r2,r3,0
CMP r2,r0
JMP[EQ] @fs_tr_err
MOVI r4,32
CMP r2,r4
JMP[EQ] @fs_tr_split
ADD r3,r3,r13
JMP @fs_tr_scan
fs_tr_split:
STB r0,r3,0
ADD r1,r3,r13
CALL @fs_skipsp
MOVI r5,0
fs_tr_num:
LDB r2,r1,0
MOVI r4,48
CMP r2,r4
JMP[LT] @fs_tr_run
MOVI r4,57
CMP r2,r4
JMP[GT] @fs_tr_run
MOVI r4,10
MUL r5,r5,r4
ADDI r2,r2,-48
ADD r5,r5,r2
ADD r1,r1,r13
JMP @fs_tr_num
fs_tr_run:
ST r5,r0,@fs_num
LD r1,r0,@fs_pathp
LD r2,r0,@fs_num
CALL @bare_fs_truncate
CMP r1,r0
JMP[NE] @fs_tr_err
LD r1,r0,@tk_id
MOVI r2,@fs_s_made
CALL @vc_puts
JMP @fs_disp_y
fs_tr_err:
LD r1,r0,@tk_id
MOVI r2,@fs_s_error
CALL @vc_puts
JMP @fs_disp_y
fs_d_ls:
; ls [PATH] uses the same native readdir service as the text shell.
LA r1,#FNB
ADDI r1,r1,3
CALL @fs_skipsp
LDB r2,r1,0
CMP r2,r0
JMP[NE] @fs_ls_have
LA r1,@fs_s_slash
fs_ls_have:
CALL @fs_savepath
ST r0,r0,@fs_i
fs_ls_l:
LA r1,#FNPATH
LA r2,@fs_i
LA r3,#FIPB
MOVI r4,64
LA r5,@fs_typ
CALL @bare_fs_readdir
CMP r1,r0
JMP[EQ] @fs_ls_d
LA r1,#FIPB
CALL @fs_putb
LD r1,r0,@fs_typ
CMP r1,r0
JMP[EQ] @fs_ls_nl
LD r1,r0,@tk_id
MOVI r2,47
CALL @vc_putc
fs_ls_nl:
LD r1,r0,@tk_id
MOVI r2,10
CALL @vc_putc
JMP @fs_ls_l
fs_ls_d:
JMP @fs_disp_y
; execbig N: allocate an RWX region, fill it with valid NOP words, copy a
; base-relative tail that writes 0x4B through r12, CALLR it, and verify the
; result.  The region is at a runtime heap base, so this is a relocatable
; executable path independent of the 64K GUI cart slot.
fs_d_execbig:
LA r1,#FNB
ADDI r1,r1,8
CALL @fs_skipsp
MOVI r5,0
eb_num:
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @eb_go
MOVI r4,48
CMP r2,r4
JMP[LT] @eb_bad
MOVI r4,57
CMP r2,r4
JMP[GT] @eb_bad
MOVI r4,10
MUL r5,r5,r4
MOVI r4,48
SUB r2,r2,r4
ADD r5,r5,r2
ADD r1,r1,r13
JMP @eb_num
eb_go:
MOVI r4,64
CMP r5,r4
JMP[LT] @eb_bad
ST r5,r0,@fs_exec_n
LD r6,r0,@g_shell_pid
CMP r6,r0
JMP[EQ] @eb_bad
ADD r1,r5,r0
MOVI r2,7
SVC 2
CMP r1,r0
JMP[EQ] @eb_bad
ST r1,r0,@fs_exec_base
ST r0,r0,@fs_exec_i
eb_fill:
LD r3,r0,@fs_exec_i
LD r4,r0,@fs_exec_n
CMP r3,r4
JMP[GE] @eb_tail
LD r1,r0,@fs_exec_base
ADD r1,r1,r3
LA r2,@nop_tpl
MOVI r5,16
SUB r6,r4,r3
CMP r6,r5
JMP[GE] @eb_fill_len
ADD r5,r6,r0
eb_fill_len:
ST r5,r0,@fs_exec_chunk
BCOPY r1,r2,r5
LD r3,r0,@fs_exec_i
LD r5,r0,@fs_exec_chunk
ADD r3,r3,r5
ST r3,r0,@fs_exec_i
JMP @eb_fill
eb_tail:
LD r1,r0,@fs_exec_base
LD r3,r0,@fs_exec_n
MOVI r5,#BIG_TAIL_LEN
SUB r3,r3,r5
ADD r1,r1,r3
LA r2,@big_tail
MOVI r5,#BIG_TAIL_LEN
BCOPY r1,r2,r5
LD r12,r0,@fs_exec_base
LD r11,r0,@fs_exec_n
CALLR r12
LD r1,r0,@fs_exec_base
LD r3,r0,@fs_exec_n
SUB r3,r3,r13
SUB r3,r3,r13
ADD r1,r1,r3
LD r4,r1,0
MOVI r5,75
CMP r4,r5
JMP[NE] @eb_bad
LD r1,r0,@tk_id
MOVI r2,@fs_s_bigok
CALL @vc_puts
JMP @fs_disp_y
eb_bad:
LD r1,r0,@tk_id
MOVI r2,@fs_s_bigbad
CALL @vc_puts
JMP @fs_disp_y
fs_d_alloc:
LA r1,#FNB
ADDI r1,r1,6
CALL @fs_skipsp
MOVI r5,0
fs_al_num:
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @fs_al_go
MOVI r4,48
CMP r2,r4
JMP[LT] @fs_al_bad
MOVI r4,57
CMP r2,r4
JMP[GT] @fs_al_bad
MOVI r4,10
MUL r5,r5,r4
MOVI r4,48
SUB r2,r2,r4
ADD r5,r5,r2
ADD r1,r1,r13
JMP @fs_al_num
fs_al_go:
LD r6,r0,@g_shell_pid
CMP r6,r0
JMP[EQ] @fs_al_bad
ADD r1,r5,r0
MOVI r2,3
SVC 2
CMP r1,r0
JMP[EQ] @fs_al_bad
ST r1,r0,@fs_alloc_base
LD r1,r0,@tk_id
MOVI r2,@fs_s_base
CALL @vc_puts
LD r5,r0,@fs_alloc_base
CALL @fs_putdec
LD r1,r0,@tk_id
MOVI r2,10
CALL @vc_putc
JMP @fs_disp_y
fs_al_bad:
LD r1,r0,@tk_id
MOVI r2,@fs_s_allocbad
CALL @vc_puts
JMP @fs_disp_y
fs_d_mem:
LD r1,r0,@tk_id
MOVI r2,@fs_s_memout
CALL @vc_puts
LD r5,r0,@g_mem_words
CALL @fs_putdec
LD r1,r0,@tk_id
MOVI r2,@fs_s_free
CALL @vc_puts
LD r5,r0,@g_heap_free
CALL @fs_putdec
LD r1,r0,@tk_id
MOVI r2,10
CALL @vc_putc
JMP @fs_disp_y
fs_d_pwd:
LD r1,r0,@tk_id
MOVI r2,@fs_s_root
CALL @vc_puts
JMP @fs_disp_y
fs_d_help:
LD r1,r0,@tk_id
MOVI r2,@fs_s_commands
CALL @vc_puts
JMP @fs_disp_y
fs_d_exit:
LD r1,r0,@tk_id
MOVI r2,@fs_s_bye
CALL @vc_puts
MOVI r1,1
ST r1,r0,@g_quit
JMP @fs_disp_y
fs_disp_y:
MOVI r1,1
fs_disp_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; fs_skipsp: r1=byte ptr -> first non-space byte
fs_skipsp:
LDB r2,r1,0
MOVI r3,32
CMP r2,r3
JMP[EQ] @fs_sk_adv
MOVI r3,9
CMP r2,r3
JMP[NE] @fs_sk_d
fs_sk_adv:
ADD r1,r1,r13
JMP @fs_skipsp
fs_sk_d:
RET

; fs_strlen: r1=byte ptr -> r1=length
fs_strlen:
ADD r3,r1,r0
MOVI r1,0
fs_sl_l:
LDB r2,r3,0
CMP r2,r0
JMP[EQ] @fs_sl_d
ADD r1,r1,r13
ADD r3,r3,r13
JMP @fs_sl_l
fs_sl_d:
RET

fs_created:
ST r1,r0,@fs_tmp
LD r1,r0,@tk_id
MOVI r2,@fs_s_made
CALL @vc_puts
RET
fs_removed:
ST r1,r0,@fs_tmp
LD r1,r0,@tk_id
MOVI r2,@fs_s_gone
CALL @vc_puts
RET

fs_cc:
ST r15,r14,0
ADD r14,r14,r13
CALL @nfs_data
CMP r3,r0
JMP[EQ] @fs_cc_nf
SHL r1,r1,2
LA r2,#EXB
CALL @fs_expand
LA r1,#EXP_BUF
ST r1,r0,@fs_src
LD r1,r0,@tk_id
ST r1,r0,@gco_id
LA r1,@gui_c_out
LA r2,@ncc_out
ST r1,r2,0
LD r1,r0,@fs_src
CALL @ncc_compile
CALL @ncc_run
LA r2,@ncc_out
ST r0,r2,0
JMP @fs_cc_d
fs_cc_nf:
LD r1,r0,@tk_id
MOVI r2,@fs_s_nofile
CALL @vc_puts
fs_cc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

fs_list:
; Kept as the no-argument lister for callers that already use fs_list.
LA r1,@fs_s_slash
CALL @fs_savepath
ST r0,r0,@fs_i
fs_list_l:
LA r1,#FNPATH
LA r2,@fs_i
LA r3,#FIPB
MOVI r4,64
LA r5,@fs_typ
CALL @bare_fs_readdir
CMP r1,r0
JMP[EQ] @fs_list_d
LA r1,#FIPB
CALL @fs_putb
LD r1,r0,@fs_typ
CMP r1,r0
JMP[EQ] @fs_list_nl
LD r1,r0,@tk_id
MOVI r2,47
CALL @vc_putc
fs_list_nl:
LD r1,r0,@tk_id
MOVI r2,10
CALL @vc_putc
JMP @fs_list_l
fs_list_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; fs_putb: r1=byte string -> terminal
fs_putb:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@fs_ptr
fs_pb_l:
LD r1,r0,@fs_ptr
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @fs_pb_d
ADD r1,r1,r13
ST r1,r0,@fs_ptr
LD r1,r0,@tk_id
CALL @vc_putc
JMP @fs_pb_l
fs_pb_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; fs_putdec: r5=value -> terminal
fs_putdec:
ST r15,r14,0
ADD r14,r14,r13
CMP r5,r0
JMP[NE] @fs_pd_nz
LD r1,r0,@tk_id
MOVI r2,48
CALL @vc_putc
JMP @fs_pd_d
fs_pd_nz:
ST r0,r0,@fs_cnt
fs_pd_l:
MOVI r7,10
DIVU r8,r5,r7
MUL r9,r8,r7
SUB r9,r5,r9
LD r6,r0,@fs_cnt
LA r10,@FSDEC
ADD r10,r10,r6
ST r9,r10,0
ADD r6,r6,r13
ST r6,r0,@fs_cnt
ADD r5,r8,r0
CMP r5,r0
JMP[NE] @fs_pd_l
fs_pd_r:
LD r6,r0,@fs_cnt
SUB r6,r6,r13
ST r6,r0,@fs_cnt
LA r10,@FSDEC
ADD r10,r10,r6
LD r1,r10,0
ADDI r1,r1,48
ADD r2,r1,r0
LD r1,r0,@tk_id
CALL @vc_putc
LD r6,r0,@fs_cnt
CMP r6,r0
JMP[NE] @fs_pd_r
fs_pd_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; fs_savepath: r1=byte path -> FNPATH
fs_savepath:
ST r15,r14,0
ADD r14,r14,r13
LA r2,#FNPATH
MOVI r3,31
fs_sp_l:
CMP r3,r0
JMP[EQ] @fs_sp_d
LDB r5,r1,0
CMP r5,r0
JMP[EQ] @fs_sp_d
STB r5,r2,0
ADD r1,r1,r13
ADD r2,r2,r13
SUB r3,r3,r13
JMP @fs_sp_l
fs_sp_d:
STB r0,r2,0
SUB r14,r14,r13
LD r15,r14,0
RET

fs_write:
ST r15,r14,0
ADD r14,r14,r13
CALL @fs_savepath
ST r0,r0,@ce_len
MOVI r1,1
ST r1,r0,@ce_mode
LD r1,r0,@tk_id
MOVI r2,@fs_s_editmsg
CALL @vc_puts
SUB r14,r14,r13
LD r15,r14,0
RET

fs_edit:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@fs_src
CALL @fs_savepath
LD r1,r0,@fs_src
CALL @nfs_data
CMP r3,r0
JMP[EQ] @fs_ed_nf
ST r1,r0,@fs_ptr
ST r2,r0,@fs_len
; copy packed bytes into CE buffer
SHL r1,r1,2
LA r2,#CEB
LD r3,r0,@fs_len
fs_ed_l:
CMP r3,r0
JMP[EQ] @fs_ed_d
LDB r4,r1,0
STB r4,r2,0
ADD r1,r1,r13
ADD r2,r2,r13
SUB r3,r3,r13
JMP @fs_ed_l
fs_ed_d:
LD r1,r0,@fs_len
ST r1,r0,@ce_len
MOVI r1,1
ST r1,r0,@ce_mode
LD r1,r0,@tk_id
MOVI r2,@fs_s_editmsg
CALL @vc_puts
JMP @fs_ed_e
fs_ed_nf:
LD r1,r0,@tk_id
MOVI r2,@fs_s_nofile
CALL @vc_puts
fs_ed_e:
SUB r14,r14,r13
LD r15,r14,0
RET

; ce_save: write the editor buffer to the current path
ce_save:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@ce_old
ST r1,r0,@ce_len
LA r2,#CEB
ADD r2,r2,r1
STB r0,r2,0
LA r1,#FNPATH
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @ce_sv_noname
LA r1,#FNPATH
LA r2,#CE_BUF
LD r3,r0,@ce_len
CALL @nfs_write
CMP r1,r0
JMP[EQ] @ce_sv_bad
LD r1,r0,@tk_id
MOVI r2,@fs_s_saved
CALL @vc_puts
JMP @ce_prompt
ce_sv_bad:
LD r1,r0,@tk_id
MOVI r2,@fs_s_savefail
CALL @vc_puts
JMP @ce_prompt
ce_sv_noname:
LD r1,r0,@tk_id
MOVI r2,@fs_s_noname
CALL @vc_puts
JMP @ce_prompt

; fs_seed: r1=path, r2=packed source -> store with computed length
fs_seed:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@fs_p1
ST r2,r0,@fs_p2
SHL r1,r2,2
MOVI r3,0
fs_sd_l:
LDB r4,r1,0
CMP r4,r0
JMP[EQ] @fs_sd_d
ADD r1,r1,r13
ADD r3,r3,r13
JMP @fs_sd_l
fs_sd_d:
LD r1,r0,@fs_p1
LD r2,r0,@fs_p2
CALL @nfs_write
SUB r14,r14,r13
LD r15,r14,0
RET

fs_s_debug:
.str "debug"
fs_s_cc:
.str "cc "
fs_s_run:
.str "run "
fs_s_cat:
.str "cat "
fs_s_write:
.str "write "
fs_s_edit:
.str "edit "
fs_s_mkdir:
.str "mkdir "
fs_s_rm:
.str "rm "
fs_s_execbig:
.str "execbig "
fs_s_bigok:
.str "big ok\n"
fs_s_bigbad:
.str "big fail\n"
fs_s_alloc:
.str "alloc "
fs_s_base:
.str "base "
fs_s_allocbad:
.str "alloc fail\n"
fs_s_mem:
.str "mem"
fs_s_memout:
.str "mem "
fs_s_free:
.str " free "
fs_s_ls:
.str "ls"
fs_s_pwd:
.str "pwd"
fs_s_root:
.str "/\n"
fs_s_made:
.str "ok\n"
fs_s_gone:
.str "removed\n"
fs_s_nofile:
.str "no file\n"
fs_s_error:
.str "error\n"
fs_s_bye:
.str "bye\n"
fs_s_slash:
.str "/"
fs_s_nl:
.str "\n"
fs_s_stat:
.str "stat "
fs_s_rmdir:
.str "rmdir "
fs_s_truncate:
.str "truncate "
fs_s_help:
.str "help"
fs_s_exit:
.str "exit"
fs_s_file:
.str "file"
fs_s_dir:
.str "dir"
fs_s_size:
.str " size="
fs_s_mode:
.str " mode="
fs_s_commands:
.str "commands: ls [PATH] | cat PATH | write PATH [TEXT] | mkdir PATH | rmdir PATH | rm PATH | stat PATH | truncate PATH N | pwd | help | exit\n"
fs_s_saved:
.str "saved\n"
fs_s_savefail:
.str "save failed\n"
fs_s_noname:
.str "no file name\n"
fs_s_editmsg:
.str "C editor: .run .save .demo .clear .quit\n> "
fs_pathp:
.word 0
fs_textp:
.word 0
fs_textlen:
.word 0
fs_num:
.word 0
fs_alloc_base:
.word 0
fs_exec_base:
.word 0
fs_exec_n:
.word 0
fs_exec_i:
.word 0
fs_exec_chunk:
.word 0
; 16 valid NOP words copied repeatedly into a loaded code region.
nop_tpl:
NOP
NOP
NOP
NOP
NOP
NOP
NOP
NOP
NOP
NOP
NOP
NOP
NOP
NOP
NOP
NOP
; Base-relative tail: r11=size, r12=base; write 0x4B at base+size-1.
.equ BIG_TAIL_LEN 7
big_tail:
MOVI r13,1
ADD r5,r12,r11
SUB r5,r5,r13
SUB r5,r5,r13
MOVI r6,75
ST r6,r5,0
RET
fs_typ:
.word 0
fs_statbuf:
.word 0,0,0,0
fs_i:
.word 0
fs_ent:
.word 0
fs_ptr:
.word 0
fs_left:
.word 0
fs_len:
.word 0
fs_src:
.word 0
fs_p1:
.word 0
fs_p2:
.word 0
fs_tmp:
.word 0
fs_row:
.word 0
fs_col:
.word 0
fs_pcol:
.word 0
fs_rprompt:
.word 2
fs_start:
.word 0
fs_base:
.word 0
fs_n:
.word 0
fs_cnt:
.word 0
FSDEC:
.word 0,0,0,0,0,0,0,0,0,0
fs_s_prompt:
.str "> "
; ================================================================== INCLUDE EXPANDER
; fs_match: r1=byte src r2=packed string -> r1=1/0, r2=advanced source
fs_match:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@fx_p
SHL r2,r2,2
fm_l:
LDB r3,r2,0
CMP r3,r0
JMP[EQ] @fm_y
LD r1,r0,@fx_p
LDB r4,r1,0
CMP r3,r4
JMP[NE] @fm_n
LD r1,r0,@fx_p
ADD r1,r1,r13
ST r1,r0,@fx_p
ADD r2,r2,r13
JMP @fm_l
fm_y:
LD r2,r0,@fx_p
MOVI r1,1
JMP @fm_d
fm_n:
MOVI r1,0
fm_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; fs_expand: r1=source byte ptr, r2=dest byte ptr -> r1=end dest byte ptr.
; Copies text and expands #include "path" recursively (depth <= 8).
fs_expand:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,@fx_srcb
ST r2,r0,@fx_dstb
LD r1,r0,@fx_depth
ADD r1,r1,r13
ST r1,r0,@fx_depth
MOVI r2,8
CMP r1,r2
JMP[GT] @fx_fail
LD r3,r0,@fx_srcb
LD r4,r0,@fx_dstb
MOVI r1,1
ST r1,r0,@fx_bol
fx_loop:
LDB r5,r3,0
CMP r5,r0
JMP[EQ] @fx_done
LD r6,r0,@fx_bol
CMP r6,r0
JMP[EQ] @fx_copyc
MOVI r7,32
CMP r5,r7
JMP[EQ] @fx_copyc
MOVI r7,9
CMP r5,r7
JMP[EQ] @fx_copyc
MOVI r7,10
CMP r5,r7
JMP[EQ] @fx_copyc
MOVI r7,35
CMP r5,r7
JMP[EQ] @fx_dir
ST r0,r0,@fx_bol
fx_copyc:
LA r7,#FXEND
CMP r4,r7
JMP[GE] @fx_done
STB r5,r4,0
ADD r3,r3,r13
ADD r4,r4,r13
MOVI r7,10
CMP r5,r7
JMP[EQ] @fx_bol1
MOVI r7,32
CMP r5,r7
JMP[EQ] @fx_loop
MOVI r7,9
CMP r5,r7
JMP[EQ] @fx_loop
ST r0,r0,@fx_bol
JMP @fx_loop
fx_bol1:
MOVI r7,1
ST r7,r0,@fx_bol
JMP @fx_loop
fx_dir:
ADD r1,r3,r13
fx_dws:
LDB r6,r1,0
MOVI r7,32
CMP r6,r7
JMP[EQ] @fx_dadv
MOVI r7,9
CMP r6,r7
JMP[NE] @fx_dchk
fx_dadv:
ADD r1,r1,r13
JMP @fx_dws
fx_dchk:
ST r3,r14,0
ADD r14,r14,r13
ST r4,r14,0
ADD r14,r14,r13
LA r2,@fx_s_include
CALL @fs_match
SUB r14,r14,r13
LD r4,r14,0
SUB r14,r14,r13
LD r3,r14,0
CMP r1,r0
JMP[EQ] @fx_copyline
fx_iws:
LDB r6,r2,0
MOVI r7,32
CMP r6,r7
JMP[EQ] @fx_iadv
MOVI r7,9
CMP r6,r7
JMP[NE] @fx_iquote
fx_iadv:
ADD r2,r2,r13
JMP @fx_iws
fx_iquote:
MOVI r7,34
CMP r6,r7
JMP[NE] @fx_copyline
ADD r2,r2,r13
LA r1,#FIPB
fx_ipath:
LDB r6,r2,0
CMP r6,r0
JMP[EQ] @fx_copyline
MOVI r7,34
CMP r6,r7
JMP[EQ] @fx_ipath_d
STB r6,r1,0
ADD r1,r1,r13
ADD r2,r2,r13
JMP @fx_ipath
fx_ipath_d:
STB r0,r1,0
ST r3,r14,0
ADD r14,r14,r13
ST r4,r14,0
ADD r14,r14,r13
LA r1,#FIPB
CALL @nfs_data
ST r3,r0,@fx_found
SUB r14,r14,r13
LD r4,r14,0
SUB r14,r14,r13
LD r3,r14,0
LD r6,r0,@fx_found
CMP r6,r0
JMP[EQ] @fx_skip
SHL r1,r1,2
ST r3,r14,0
ADD r14,r14,r13
ST r4,r14,0
ADD r14,r14,r13
ADD r2,r4,r0
CALL @fs_expand
ST r1,r0,@fx_tmp
SUB r14,r14,r13
LD r4,r14,0
SUB r14,r14,r13
LD r3,r14,0
LD r4,r0,@fx_tmp
fx_skip:
LDB r6,r3,0
CMP r6,r0
JMP[EQ] @fx_done
ADD r3,r3,r13
MOVI r7,10
CMP r6,r7
JMP[NE] @fx_skip
MOVI r6,1
ST r6,r0,@fx_bol
JMP @fx_loop
fx_copyline:
LDB r5,r3,0
CMP r5,r0
JMP[EQ] @fx_done
LA r7,#FXEND
CMP r4,r7
JMP[GE] @fx_done
STB r5,r4,0
ADD r3,r3,r13
ADD r4,r4,r13
MOVI r7,10
CMP r5,r7
JMP[NE] @fx_copyline
MOVI r6,1
ST r6,r0,@fx_bol
JMP @fx_loop
fx_done:
STB r0,r4,0
ADD r1,r4,r0
LD r6,r0,@fx_depth
SUB r6,r6,r13
ST r6,r0,@fx_depth
SUB r14,r14,r13
LD r15,r14,0
RET
fx_fail:
MOVI r1,0
SUB r14,r14,r13
LD r15,r14,0
RET
fx_s_include:
.str "include"
fx_srcb:
.word 0
fx_dstb:
.word 0
fx_p:
.word 0
fx_depth:
.word 0
fx_bol:
.word 0
fx_tmp:
.word 0
fx_found:
.word 0

; Native S1 browser I/O metadata and click hit testing. Browser only supplies
; physical input; window focus, geometry and dispatch belong to the guest.
g64_init:
LA r1,0xE8000
ST r0,r1,1
ST r0,r1,2
ST r0,r1,3
ST r0,r1,5
ST r0,r1,6
ST r0,r1,7
; Frame presentation protocol: busy=1 until first complete desktop.
ST r13,r1,8
LA r2,0x4652414D
ST r2,r1,9
ST r0,r0,@g64_presses
ST r0,r0,@g64_btn
LA r2,0x4E363447
ST r2,r1,0
MOVI r2,@g64_touch
ST r2,r0,@kb_touch_hook
RET
g64_mode:
LA r1,0xE8000
LD r2,r0,@fb_w
SHL r2,r2,16
LD r3,r0,@fb_h
ADD r2,r2,r3
LD r4,r1,4
CMP r2,r4
ST[NE] r2,r1,4
LD r2,r0,@wm_full_paints
ST r2,r1,5
LD r2,r0,@wm_one_paints
ST r2,r1,6
LD r2,r0,@g64_presses
ST r2,r1,7
; Publish only after all native drawing in the current event has finished.
ST r0,r1,8
LD r2,r0,@wm_zn
ST r2,r1,10
MOVI r3,0xFFFF
CMP r2,r0
JMP[EQ] @g64_pub_kind
SUB r2,r2,r13
LA r4,#ZO
ADD r4,r4,r2
LD r2,r4,0
SHL r2,r2,5
LA r4,#WT
ADD r4,r4,r2
LD r3,r4,#W_KIND
g64_pub_kind:
ST r3,r1,11
RET
; Callback receives absolute x,y and button state from existing kbd transport.
g64_touch:
ST r15,r14,0
ADD r14,r14,r13
LD r4,r0,@g64_btn
ST r3,r0,@g64_btn
CMP r3,r0
JMP[EQ] @g64_done
CMP r4,r0
JMP[NE] @g64_done
LA r12,0xE8000
ST r13,r12,8
LD r4,r0,@g64_presses
ADD r4,r4,r13
ST r4,r0,@g64_presses
ST r1,r0,@g64_x
ST r2,r0,@g64_y
LD r3,r0,@fb_h
MOVI r4,#TASKH
SUB r3,r3,r4
CMP r2,r3
JMP[LT] @g64_find
MOVI r3,#TASK_X
CMP r1,r3
JMP[GE] @g64_dock
MOVI r1,9
CALL @gui_single
JMP @g64_done
g64_dock:
SUB r1,r1,r3
MOVI r2,#TASK_PITCH
MODU r3,r1,r2
MOVI r4,#TASK_WIDTH
CMP r3,r4
JMP[GE] @g64_done
DIVU r1,r1,r2
CALL @wm_taskbar_select
JMP @g64_done
g64_find:
LD r1,r0,@wm_zn
ST r1,r0,@g64_idx
g64_next:
LD r1,r0,@g64_idx
CMP r1,r0
JMP[EQ] @g64_done
SUB r1,r1,r13
ST r1,r0,@g64_idx
LA r2,#ZO
ADD r2,r2,r1
LD r1,r2,0
ST r1,r0,@g64_id
CALL @wm_wbase
LD r2,r0,@g64_x
LD r3,r1,#W_X
CMP r2,r3
JMP[LT] @g64_next
SUB r2,r2,r3
LD r4,r1,#W_W
CMP r2,r4
JMP[GE] @g64_next
LD r3,r0,@g64_y
LD r5,r1,#W_Y
CMP r3,r5
JMP[LT] @g64_next
SUB r3,r3,r5
LD r5,r1,#W_H
CMP r3,r5
JMP[GE] @g64_next
MOVI r5,17
CMP r3,r5
JMP[LT] @g64_title
LD r5,r1,#W_KIND
MOVI r6,9
CMP r5,r6
JMP[NE] @g64_raise
; Each menu row occupies 13px; use the same mapping as numeric keys.
MOVI r5,24
CMP r3,r5
JMP[LT] @g64_raise
SUB r3,r3,r5
MOVI r5,13
DIVU r3,r3,r5
MOVI r5,8
CMP r3,r5
JMP[GE] @g64_raise
MOVI r5,49
ADD r3,r3,r5
; apps_key needs the stable window id in r1; the hit test left the base
; pointer there, which only worked while the callback ignored r1.
LD r1,r0,@g64_id
CALL @apps_key
JMP @g64_done
g64_title:
MOVI r5,#WM_CLOSE_X
SUB r4,r4,r5
CMP r2,r4
JMP[LT] @g64_max
LD r1,r0,@g64_id
CALL @wm_close
JMP @g64_done
g64_max:
MOVI r5,#WM_CTL_W
SUB r4,r4,r5
CMP r2,r4
JMP[LT] @g64_min
LD r1,r0,@g64_id
CALL @wm_raise
CALL @g_enlarge
JMP @g64_done
g64_min:
SUB r4,r4,r5
CMP r2,r4
JMP[LT] @g64_raise
LD r1,r0,@g64_id
CALL @wm_minimize
JMP @g64_done
g64_raise:
LD r1,r0,@g64_id
CALL @wm_raise
g64_done:
SUB r14,r14,r13
LD r15,r14,0
RET
g64_presses:
.word 0
g64_btn:
.word 0
g64_x:
.word 0
g64_y:
.word 0
g64_idx:
.word 0
g64_id:
.word 0

.include "../nan/rootfs_seed.nas"

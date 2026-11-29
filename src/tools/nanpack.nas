; nanpack.nas - raw-NaN image packer (G2/H4).
;
; Input disk (IDE primary master 0xE0):
;   LBA 0..128   boot + native kernel + this packer as the guest
;   LBA 1000     ASCII header:
;                NPK1 <gold_lba> <gold_text_bytes> <guest_lba> <guest_text_bytes>
;   LBA gold_lba GOLD hex text (src/native/nan16_x86.nan)
;   LBA guest_lba guest word text (src/nan/*.nan)
;
; Output disk (IDE primary slave 0xF0):
;   LBA 0        boot sector (LMAX patched at offset 504..507)
;   LBA 1..128   kernel, zero-padded to 64 KiB
;   LBA 129..    guest words, 8 bytes each, zero-padded to a sector
;
; The output body is byte-identical to tools/mkimg.awk + mkall padding for a
; guest with no cartridges.  No host awk/dd/xxd in the packing path.
.org 0
JMP @main

.equ P_DATA   0x1F0
.equ P_COUNT  0x1F2
.equ P_LBA0   0x1F3
.equ P_LBA1   0x1F4
.equ P_LBA2   0x1F5
.equ P_DRIVE  0x1F6
.equ P_CMD    0x1F7
.equ P_STAT   0x1F7

; word-addressed ATA buffers and their byte-addressed parser views
.equ HBUFW    0x200000
.equ HBUFB    0x800000
.equ GOLDW    0x280000
.equ GOLDB    0xA00000
.equ TXTW     0x400000
.equ TXTB     0x1000000
.equ OBW      0x700000
.equ OBB      0x1C00000
.equ BOOTW    0x701000
.equ BOOTB    0x1C04000
.equ STACK    0xE000

; static state words (runtime-zeroed guest memory above the image)
.equ V_PTR     0x3000
.equ V_GEND    0x3001
.equ V_GOLDLBA 0x3002
.equ V_GOLDLEN 0x3003
.equ V_GSTLBA  0x3004
.equ V_GSTLEN  0x3005
.equ V_OUTSEC  0x3006
.equ V_OUTIDX  0x3007
.equ V_LMAX    0x3008
.equ V_F1      0x3009
.equ V_PAY     0x300A
.equ V_F3      0x300B
.equ V_FILL    0x300C
.equ V_IOBUF   0x300D
.equ V_IOLBA   0x300E
.equ V_TMP     0x300F

main:
MOVI r13,1
MOVI r14,#STACK

; ---- header at LBA 1000 ----
MOVI r1,1000
LA r2,#HBUFW
CALL @rd_sec

LA r1,#HBUFB+4
ST r1,r0,#V_PTR
CALL @pd
ST r1,r0,#V_GOLDLBA
CALL @pd
ST r1,r0,#V_GOLDLEN
CALL @pd
ST r1,r0,#V_GSTLBA
CALL @pd
ST r1,r0,#V_GSTLEN
; ---- read the two text bundles ----
LD r1,r0,#V_GOLDLBA
LA r2,#GOLDW
LD r3,r0,#V_GOLDLEN
CALL @rd_bytes
LD r1,r0,#V_GSTLBA
LA r2,#TXTW
LD r3,r0,#V_GSTLEN
CALL @rd_bytes
; ---- GOLD text -> kernel sectors 1..128 + saved boot sector ----
ST r0,r0,#V_OUTSEC
ST r0,r0,#V_OUTIDX
LA r10,#GOLDB
LD r11,r0,#V_GOLDLEN
ADD r11,r10,r11
ST r10,r0,#V_PTR
ST r11,r0,#V_GEND
MOVI r12,0                  ; nibble pending flag
gp_loop:
LD r10,r0,#V_PTR
LD r11,r0,#V_GEND
CMP r10,r11
JMP[GE] @gp_done
LDB r4,r10,0
ADDI r10,r10,1
ST r10,r0,#V_PTR
CMP r4,r0
JMP[EQ] @gp_done
MOVI r5,59                  ; ';'
CMP r4,r5
JMP[EQ] @gp_comment
MOVI r5,10                  ; LF
CMP r4,r5
JMP[EQ] @gp_loop
MOVI r5,13                  ; CR
CMP r4,r5
JMP[EQ] @gp_loop
CALL @hexv
MOVI r5,16
CMP r1,r5
JMP[GE] @gp_loop
CMP r12,r0
JMP[NE] @gp_low
ST r1,r0,#V_TMP
MOVI r12,1
JMP @gp_loop
gp_low:
LD r2,r0,#V_TMP
SHL r2,r2,4
BOOL.14 r1,r2,r1
MOVI r12,0
CALL @putb
; stop after the full 66048-byte boot+kernel window
LD r2,r0,#V_OUTSEC
MOVI r3,129
CMP r2,r3
JMP[GE] @gp_done
JMP @gp_loop
gp_comment:
LD r10,r0,#V_PTR
LD r11,r0,#V_GEND
CMP r10,r11
JMP[GE] @gp_done
LDB r4,r10,0
ADDI r10,r10,1
ST r10,r0,#V_PTR
MOVI r5,10
CMP r4,r5
JMP[NE] @gp_comment
JMP @gp_loop
gp_done:
; zero-fill the boot/kernel window to 129 sectors
gp_pad:
LD r2,r0,#V_OUTSEC
MOVI r3,129
CMP r2,r3
JMP[GE] @gp_padded
MOVI r1,0
CALL @putb
JMP @gp_pad
gp_padded:

; ---- guest text -> words at LBA 129 ----
MOVI r1,129
ST r1,r0,#V_OUTSEC
ST r0,r0,#V_OUTIDX
ST r0,r0,#V_LMAX
LA r10,#TXTB
LD r11,r0,#V_GSTLEN
ADD r11,r10,r11
ST r10,r0,#V_PTR
ST r11,r0,#V_GEND
gl_loop:
LD r10,r0,#V_PTR
LD r11,r0,#V_GEND
CMP r10,r11
JMP[GE] @gl_done
LDB r4,r10,0
CMP r4,r0
JMP[EQ] @gl_done
MOVI r5,10
CMP r4,r5
JMP[EQ] @gl_blank
MOVI r5,59
CMP r4,r5
JMP[EQ] @gl_comment
; <4 hex> _ <8 hex> _ <4 hex>
CALL @ph4
ST r1,r0,#V_F1
CALL @skip1
CALL @ph8
ST r1,r0,#V_PAY
CALL @skip1
CALL @ph4
ST r1,r0,#V_F3
CALL @skipline
CALL @emit_word
LD r1,r0,#V_LMAX
ADDI r1,r1,1
ST r1,r0,#V_LMAX
JMP @gl_loop
gl_blank:
CALL @skip1
JMP @gl_loop
gl_comment:
CALL @skipline
JMP @gl_loop
gl_done:

; pad to the mkimg minimum of 4096 words
gl_minsz:
ST r0,r0,#V_F1
ST r0,r0,#V_PAY
ST r0,r0,#V_F3
LD r1,r0,#V_LMAX
MOVI r2,4096
CMP r1,r2
JMP[GE] @gl_flush
MOVI r1,0
CALL @emit_word
LD r1,r0,#V_LMAX
ADDI r1,r1,1
ST r1,r0,#V_LMAX
JMP @gl_minsz

gl_flush:
; zero the tail of the last partial sector and write it
LD r3,r0,#V_OUTIDX
CMP r3,r0
JMP[EQ] @gl_boot
LA r2,#OBB
ADD r2,r2,r3
MOVI r5,512
SUB r5,r5,r3
gl_z:
STB r0,r2,0
ADDI r2,r2,1
SUB r5,r5,r13
JMP[NE] @gl_z
LD r1,r0,#V_OUTSEC
LA r2,#OBW
CALL @wr_sec
ST r0,r0,#V_OUTIDX
LD r1,r0,#V_OUTSEC
ADDI r1,r1,1
ST r1,r0,#V_OUTSEC

; ---- patch LMAX into the saved boot sector and publish it last ----
gl_boot:
LD r1,r0,#V_LMAX
LA r2,#BOOTB
ADDI r2,r2,504
STB r1,r2,0
SHR r3,r1,8
STB r3,r2,1
SHR r3,r1,16
STB r3,r2,2
SHR r3,r1,24
STB r3,r2,3
MOVI r1,0
LA r2,#BOOTW
CALL @wr_sec

LA r1,@s_end
CALL @puts
HALT

; ---------------------------------------------------------------- emit_word
; write F1 big-endian, PAY little-endian, F3 little-endian as 8 bytes
emit_word:
ST r15,r14,0
ADD r14,r14,r13
; first head comes from the text's third field, little-endian
LD r1,r0,#V_F3
CALL @putb
LD r1,r0,#V_F3
SHR r1,r1,8
CALL @putb
; payload little-endian
LD r1,r0,#V_PAY
CALL @putb
LD r1,r0,#V_PAY
SHR r1,r1,8
CALL @putb
LD r1,r0,#V_PAY
SHR r1,r1,16
CALL @putb
LD r1,r0,#V_PAY
SHR r1,r1,24
CALL @putb
; second head comes from the text's first field, little-endian
LD r1,r0,#V_F1
CALL @putb
LD r1,r0,#V_F1
SHR r1,r1,8
CALL @putb
SUB r14,r14,r13
LD r15,r14,0
RET

; ---------------------------------------------------------------- putb
; append byte r1 to the current output sector; LBA 0 goes to BOOTB
putb:
ST r15,r14,0
ADD r14,r14,r13
MOVI r2,0
LD r5,r0,#V_OUTSEC
CMP r5,r0
JMP[NE] @pb_kern
LA r2,#BOOTB
JMP @pb_store
pb_kern:
LA r2,#OBB
pb_store:
LD r3,r0,#V_OUTIDX
ADD r2,r2,r3
STB r1,r2,0
ADDI r3,r3,1
ST r3,r0,#V_OUTIDX
MOVI r4,512
CMP r3,r4
JMP[LT] @pb_done
ST r0,r0,#V_OUTIDX
LD r5,r0,#V_OUTSEC
CMP r5,r0
JMP[EQ] @pb_next
LA r2,#OBW
ADD r1,r5,r0
CALL @wr_sec
pb_next:
LD r5,r0,#V_OUTSEC
ADDI r5,r5,1
ST r5,r0,#V_OUTSEC
pb_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---------------------------------------------------------------- text helpers
; pd: parse decimal at V_PTR (skips leading non-digits), returns r1=value
pd:
ST r15,r14,0
ADD r14,r14,r13
MOVI r6,0
MOVI r9,0
pd_l:
LD r1,r0,#V_PTR
LDB r4,r1,0
MOVI r5,48
CMP r4,r5
JMP[LT] @pd_nondigit
MOVI r5,57
CMP r4,r5
JMP[GT] @pd_nondigit
MOVI r5,10
MUL r6,r6,r5
MOVI r5,48
SUB r4,r4,r5
ADD r6,r6,r4
MOVI r9,1
ADDI r1,r1,1
ST r1,r0,#V_PTR
JMP @pd_l
pd_nondigit:
CMP r9,r0
JMP[NE] @pd_done
ADDI r1,r1,1
ST r1,r0,#V_PTR
JMP @pd_l
pd_done:
ADD r1,r6,r0
SUB r14,r14,r13
LD r15,r14,0
RET

; hexv: r4=char -> r1=0..15, or 16 if not hex
hexv:
MOVI r1,16
MOVI r2,48
CMP r4,r2
JMP[LT] @hv_alpha
MOVI r2,57
CMP r4,r2
JMP[GT] @hv_alpha
MOVI r1,48
SUB r4,r4,r1
ADD r1,r4,r0
RET
hv_alpha:
MOVI r2,65
CMP r4,r2
JMP[LT] @hv_lower
MOVI r2,70
CMP r4,r2
JMP[GT] @hv_lower
MOVI r1,55
SUB r4,r4,r1
ADD r1,r4,r0
RET
hv_lower:
MOVI r2,97
CMP r4,r2
JMP[LT] @hv_bad
MOVI r2,102
CMP r4,r2
JMP[GT] @hv_bad
MOVI r1,87
SUB r4,r4,r1
ADD r1,r4,r0
RET
hv_bad:
MOVI r1,16
RET

; ph4/ph8: parse exactly 4/8 hex digits at V_PTR, returns r1=value
ph4:
MOVI r7,4
JMP @ph_n
ph8:
MOVI r7,8
ph_n:
ST r15,r14,0
ADD r14,r14,r13
MOVI r6,0
ph_l:
LD r1,r0,#V_PTR
LDB r4,r1,0
ADDI r1,r1,1
ST r1,r0,#V_PTR
CALL @hexv
MOVI r5,16
CMP r1,r5
JMP[EQ] @ph_bad
SHL r6,r6,4
BOOL.14 r6,r6,r1
SUB r7,r7,r13
JMP[NE] @ph_l
ADD r1,r6,r0
JMP @ph_done
ph_bad:
MOVI r1,0
ph_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; skip1: advance V_PTR by one byte
skip1:
LD r1,r0,#V_PTR
ADDI r1,r1,1
ST r1,r0,#V_PTR
RET

; skipline: leave V_PTR just after the next LF or at NUL/end
skipline:
ST r15,r14,0
ADD r14,r14,r13
sl_l:
LD r1,r0,#V_PTR
LD r2,r0,#V_GEND
CMP r1,r2
JMP[GE] @sl_done
LDB r4,r1,0
CMP r4,r0
JMP[EQ] @sl_done
ADDI r1,r1,1
ST r1,r0,#V_PTR
MOVI r5,10
CMP r4,r5
JMP[NE] @sl_l
sl_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; puts: r1 = packed .str word address
puts:
ST r15,r14,0
ADD r14,r14,r13
MOVI r6,4
pu_l:
LD r2,r1,0
MOVI r3,255
BOOL.8 r4,r2,r3
CMP r4,r0
JMP[EQ] @pu_done
PUTC r4
SHR r2,r2,8
BOOL.8 r4,r2,r3
CMP r4,r0
JMP[EQ] @pu_done
PUTC r4
SHR r2,r2,8
BOOL.8 r4,r2,r3
CMP r4,r0
JMP[EQ] @pu_done
PUTC r4
SHR r2,r2,8
BOOL.8 r4,r2,r3
CMP r4,r0
JMP[EQ] @pu_done
PUTC r4
ADDI r1,r1,1
JMP @pu_l
pu_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---------------------------------------------------------------- ATA PIO
; The proven library driver handles the primary master.  The output disk is
; the primary slave (drive select 0xF0); its write path is the same code with
; the drive bit flipped.
.include "../lib/ata.nas"

; rd_sec: r1=LBA, r2=buffer (primary master)
rd_sec:
JMP @ata_read28

; rd_bytes: r1=LBA, r2=byte address, r3=byte count
rd_bytes:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#V_IOLBA
ST r2,r0,#V_IOBUF
ST r3,r0,#V_TMP
rb_l:
LD r3,r0,#V_TMP
CMP r3,r0
JMP[LE] @rb_done
LD r1,r0,#V_IOLBA
LD r2,r0,#V_IOBUF
CALL @ata_read28
LD r1,r0,#V_IOLBA
ADDI r1,r1,1
ST r1,r0,#V_IOLBA
LD r2,r0,#V_IOBUF
ADDI r2,r2,128
ST r2,r0,#V_IOBUF
LD r3,r0,#V_TMP
MOVI r4,512
CMP r3,r4
JMP[LE] @rb_end
SUB r3,r3,r4
ST r3,r0,#V_TMP
JMP @rb_l
rb_end:
ST r0,r0,#V_TMP
JMP @rb_l
rb_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; wr_sec: r1=LBA, r2=buffer; write one sector to the primary slave and flush
wr_sec:
ST r15,r0,@aws_ret
ADD r10,r1,r0
ADD r11,r2,r0
MOVI r1,#ATA_DRIVE
MOVI r2,0xF0
SHR r3,r10,24
MOVI r4,15
BOOL.8 r3,r3,r4
BOOL.14 r2,r2,r3
OUTB r2,r1
CALL @ata_delay
MOVI r1,#ATA_SECCOUNT
MOVI r2,1
OUTB r2,r1
MOVI r1,#ATA_LBA0
MOVI r2,255
BOOL.8 r2,r10,r2
OUTB r2,r1
MOVI r1,#ATA_LBA1
SHR r3,r10,8
MOVI r2,255
BOOL.8 r2,r3,r2
OUTB r2,r1
MOVI r1,#ATA_LBA2
SHR r3,r10,16
MOVI r2,255
BOOL.8 r2,r3,r2
OUTB r2,r1
MOVI r1,#ATA_CMD
MOVI r2,0x30
OUTB r2,r1
CALL @ata_wait_bsy
CALL @ata_wait_drq
MOVI r1,#ATA_DATA
MOVI r12,128
aws_l:
MOVI r4,0xFFFF
LD r3,r11,0
BOOL.8 r5,r3,r4
OUTW r5,r1
SHR r3,r3,16
BOOL.8 r3,r3,r4
OUTW r3,r1
ADD r11,r11,r13
SUB r12,r12,r13
JMP[NE] @aws_l
MOVI r1,#ATA_CMD
MOVI r2,0xE7
OUTB r2,r1
CALL @ata_wait_bsy
LD r15,r0,@aws_ret
RET
aws_ret:
.word 0

s_end:
.str ";END\n"
s_fail:
.str ";PKERR\n"

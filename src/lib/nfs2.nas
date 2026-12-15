; nfs2.nas — path-addressed NaN file store (NPAF), raw NaN16, RAM only.
; Paths are absolute byte strings up to 31 chars. Files and directories live
; in a flat table keyed by full path; the arena stores packed bytes (4/word).
; API (r0=0, r13=1):
;   nfs_format                 -> reset the store
;   nfs_count                  -> r1=number of live entries
;   nfs_entry   r1=index       -> r1=entry or 0
;   nfs_find    r1=path        -> r1=entry or 0
;   nfs_create  r1=path r2=dir -> r1=entry or 0
;   nfs_delete  r1=path        -> r1=1 removed / 0 absent
;   nfs_write   r1=path r2=src r3=bytes -> r1=entry or 0
;   nfs_data    r1=path        -> r1=data word ptr r2=bytes r3=found
;   nfs_stat    r1=path        -> r1=size r2=dir r3=found
;   nfs_is_dir  r1=path        -> r1=1/0
;   nfs_readdir r1=dir r2=index -> r1=entry r2=name byte ptr r3=size r4=dir
;   nfs_rename  r1=old r2=new    -> r1=1/0 (files; dir children are not rewritten)
;   nfs_truncate r1=path         -> r1=1/0 (size only; arena is not reclaimed)
;   nfs_save                     -> r1=0 snapshot saved / -1 error
;   nfs_load                     -> r1=1 valid snapshot loaded / 0 absent
;   nfs_sync                     -> mutation hook, same body as nfs_save
; The NPAF cache starts after the shell/ncc image at 0x80000; 0x88000
; overlapped ncc once the compiler grew past the old cart.
.equ NFS_BASE    0x90000
.equ NFS_MAGIC   0x4E504146
.equ NFS_MAX     1024
.equ NFS_CAP     16000000
.equ NF_E_USED   0
.equ NF_E_DIR    1
.equ NF_E_SIZE   2
.equ NF_E_OFF    3
.equ NF_E_PLEN   4
.equ NF_E_PATH   5
.equ NF_E_SZ     16

.equ W_NF_PATH 0xF0532
.equ W_NF_SRC  0xF0533
.equ W_NF_SIZE 0xF0534
.equ W_NF_ENT  0xF0535
.equ W_NF_DIR  0xF0536
.equ W_NF_IDX  0xF0537
.equ W_NF_DIRP 0xF0538
.equ W_NF_SCAN 0xF0539
.equ W_NF_COUNT 0xF053A
.equ W_NF_TMP2 0xF053B
.equ W_NF_OLD  0xF053C
.equ W_NF_NEW  0xF053D
; ATA sync scratch (these were previously implicit/global 0)
.equ W_DK_N    0xF053E
.equ W_DK_I    0xF053F
.equ W_DK_C    0xF0540
.equ NFS_DISK_LBA 16384
.equ NFS_HDR 20000000

nfs_format:
ST r15,r14,0
ADD r14,r14,r13
LA r1,#NFS_BASE
LA r2,0x4E504146
ST r2,r1,0
ST r0,r1,1
ST r0,r1,2
LA r2,#NFS_CAP
ST r2,r1,3
MOVI r2,#NFS_MAX
ST r2,r1,4
MOVI r2,1
ST r2,r1,5
MOVI r3,0
nfs_fmt_l:
MOVI r4,#NFS_MAX
CMP r3,r4
JMP[GE] @nfs_fmt_d
MOVI r4,#NF_E_SZ
MUL r4,r3,r4
LA r5,#NFS_BASE
ADDI r5,r5,8
ADD r4,r4,r5
ST r0,r4,#NF_E_USED
ADD r3,r3,r13
JMP @nfs_fmt_l
nfs_fmt_d:
SUB r14,r14,r13
LD r15,r14,0
RET

nfs_count:
LA r1,#NFS_BASE
LD r1,r1,1
RET

; nf2_streq: r1,r2 byte strings -> 1/0
nf2_streq:
nf2_se_l:
LDB r3,r1,0
LDB r4,r2,0
CMP r3,r4
JMP[NE] @nf2_se_n
CMP r3,r0
JMP[EQ] @nf2_se_y
ADD r1,r1,r13
ADD r2,r2,r13
JMP @nf2_se_l
nf2_se_y:
MOVI r1,1
RET
nf2_se_n:
MOVI r1,0
RET

; nf2_strcpy: r1=dst r2=src r3=max -> r1=len
nf2_strcpy:
ST r15,r14,0
ADD r14,r14,r13
MOVI r4,0
nf2_sc_l:
CMP r4,r3
JMP[GE] @nf2_sc_d
LDB r5,r2,0
CMP r5,r0
JMP[EQ] @nf2_sc_d
STB r5,r1,0
ADD r1,r1,r13
ADD r2,r2,r13
ADD r4,r4,r13
JMP @nf2_sc_l
nf2_sc_d:
STB r0,r1,0
ADD r1,r4,r0
SUB r14,r14,r13
LD r15,r14,0
RET

nfs_find:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_NF_PATH
ST r0,r0,#W_NF_IDX
nfs_f_l:
LD r2,r0,#W_NF_IDX
MOVI r3,#NFS_MAX
CMP r2,r3
JMP[GE] @nfs_f_n
MOVI r3,#NF_E_SZ
MUL r3,r2,r3
LA r4,#NFS_BASE
ADDI r4,r4,8
ADD r3,r3,r4
ST r3,r0,#W_NF_ENT
LD r4,r3,#NF_E_USED
CMP r4,r0
JMP[EQ] @nfs_f_nx
ADDI r1,r3,#NF_E_PATH
SHL r1,r1,2
LD r2,r0,#W_NF_PATH
CALL @nf2_streq
CMP r1,r0
JMP[EQ] @nfs_f_nx
LD r1,r0,#W_NF_ENT
JMP @nfs_f_d
nfs_f_nx:
LD r2,r0,#W_NF_IDX
ADD r2,r2,r13
ST r2,r0,#W_NF_IDX
JMP @nfs_f_l
nfs_f_n:
MOVI r1,0
nfs_f_d:
SUB r14,r14,r13
LD r15,r14,0
RET

nfs_entry:
ST r15,r14,0
ADD r14,r14,r13
MOVI r2,#NFS_MAX
CMP r1,r2
JMP[GE] @nfs_e_n
MOVI r2,#NF_E_SZ
MUL r2,r1,r2
LA r3,#NFS_BASE
ADDI r3,r3,8
ADD r2,r2,r3
LD r3,r2,#NF_E_USED
CMP r3,r0
JMP[EQ] @nfs_e_n
ADD r1,r2,r0
JMP @nfs_e_d
nfs_e_n:
MOVI r1,0
nfs_e_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; nfs_create: r1=path r2=dir -> entry or 0
nfs_create:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_NF_PATH
ST r2,r0,#W_NF_DIR
CALL @nfs_find
CMP r1,r0
JMP[NE] @nfs_c_d
ST r0,r0,#W_NF_IDX
nfs_c_l:
LD r2,r0,#W_NF_IDX
MOVI r3,#NFS_MAX
CMP r2,r3
JMP[GE] @nfs_c_n
MOVI r3,#NF_E_SZ
MUL r3,r2,r3
LA r4,#NFS_BASE
ADDI r4,r4,8
ADD r3,r3,r4
ST r3,r0,#W_NF_ENT
LD r4,r3,#NF_E_USED
CMP r4,r0
JMP[EQ] @nfs_c_use
LD r2,r0,#W_NF_IDX
ADD r2,r2,r13
ST r2,r0,#W_NF_IDX
JMP @nfs_c_l
nfs_c_use:
MOVI r4,1
ST r4,r3,#NF_E_USED
LD r4,r0,#W_NF_DIR
ST r4,r3,#NF_E_DIR
ST r0,r3,#NF_E_SIZE
ST r0,r3,#NF_E_OFF
ADDI r1,r3,#NF_E_PATH
SHL r1,r1,2
LD r2,r0,#W_NF_PATH
MOVI r3,31
CALL @nf2_strcpy
LD r2,r0,#W_NF_ENT
ST r1,r2,#NF_E_PLEN
LA r3,#NFS_BASE
LD r4,r3,1
ADD r4,r4,r13
ST r4,r3,1
ADD r1,r2,r0
ST r1,r0,#W_NF_TMP2
CALL @nfs_sync
LD r1,r0,#W_NF_TMP2
JMP @nfs_c_d
nfs_c_n:
MOVI r1,0
nfs_c_d:
SUB r14,r14,r13
LD r15,r14,0
RET

nfs_delete:
ST r15,r14,0
ADD r14,r14,r13
CALL @nfs_find
CMP r1,r0
JMP[EQ] @nfs_d_n
ST r0,r1,#NF_E_USED
LA r2,#NFS_BASE
LD r3,r2,1
CMP r3,r0
JMP[EQ] @nfs_d_ok
SUB r3,r3,r13
ST r3,r2,1
nfs_d_ok:
MOVI r1,1
ST r1,r0,#W_NF_TMP2
CALL @nfs_sync
LD r1,r0,#W_NF_TMP2
JMP @nfs_d
nfs_d_n:
MOVI r1,0
nfs_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; nfs_write: r1=path r2=src word ptr r3=bytes -> entry or 0
nfs_write:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_NF_PATH
ST r2,r0,#W_NF_SRC
ST r3,r0,#W_NF_SIZE
MOVI r2,0
CALL @nfs_create
CMP r1,r0
JMP[EQ] @nfs_w_d
ST r1,r0,#W_NF_ENT
LA r2,#NFS_BASE
LD r3,r2,2
LD r4,r0,#W_NF_SIZE
ADDI r5,r4,3
SHR r5,r5,2
ADDI r5,r5,1
ADD r6,r3,r5
LA r7,#NFS_CAP
CMP r6,r7
JMP[LE] @nfs_w_room
MOVI r1,0
JMP @nfs_w_d
nfs_w_room:
ST r6,r2,2
LD r1,r0,#W_NF_ENT
ST r3,r1,#NF_E_OFF
ST r4,r1,#NF_E_SIZE
LA r1,#NFS_BASE
ADDI r1,r1,8
MOVI r5,#NFS_MAX
SHL r5,r5,4
ADD r1,r1,r5
ADD r1,r1,r3
SHL r1,r1,2
LD r2,r0,#W_NF_SRC
SHL r2,r2,2
LD r3,r0,#W_NF_SIZE
nfs_w_cp:
CMP r3,r0
JMP[EQ] @nfs_w_pad
LDB r4,r2,0
STB r4,r1,0
ADD r1,r1,r13
ADD r2,r2,r13
SUB r3,r3,r13
JMP @nfs_w_cp
nfs_w_pad:
STB r0,r1,0
ADD r1,r1,r13
STB r0,r1,0
ADD r1,r1,r13
STB r0,r1,0
ADD r1,r1,r13
STB r0,r1,0
CALL @nfs_sync
LD r1,r0,#W_NF_ENT
nfs_w_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; nfs_data: r1=path -> r1=data word ptr r2=size r3=found
nfs_data:
ST r15,r14,0
ADD r14,r14,r13
CALL @nfs_find
CMP r1,r0
JMP[EQ] @nfs_dd_n
LD r2,r1,#NF_E_SIZE
LD r3,r1,#NF_E_OFF
LA r1,#NFS_BASE
ADDI r1,r1,8
MOVI r4,#NFS_MAX
SHL r4,r4,4
ADD r1,r1,r4
ADD r1,r1,r3
MOVI r3,1
JMP @nfs_dd
nfs_dd_n:
MOVI r1,0
MOVI r2,0
MOVI r3,0
nfs_dd:
SUB r14,r14,r13
LD r15,r14,0
RET


; ---- directory/stat/rename/truncate extras for Tcl ---------------------------------
; nf2_child: r1=path r2=dir -> 1 if path is an immediate child of dir.
; dir must not have a trailing slash except for root "/".  Clobbers r3..r8.
nf2_child:
ADD r6,r1,r0
ADD r7,r2,r0
LDB r3,r7,0
CMP r3,r0
JMP[EQ] @nf2_ch_no
MOVI r4,47
CMP r3,r4
JMP[NE] @nf2_ch_pre
LDB r3,r7,1
CMP r3,r0
JMP[NE] @nf2_ch_pre
ADD r8,r6,r13
JMP @nf2_ch_rest
nf2_ch_pre:
LDB r3,r7,0
CMP r3,r0
JMP[EQ] @nf2_ch_after
LDB r4,r6,0
CMP r4,r3
JMP[NE] @nf2_ch_no
ADD r6,r6,r13
ADD r7,r7,r13
JMP @nf2_ch_pre
nf2_ch_after:
LDB r3,r6,0
MOVI r4,47
CMP r3,r4
JMP[NE] @nf2_ch_no
ADD r8,r6,r13
nf2_ch_rest:
LDB r3,r8,0
CMP r3,r0
JMP[EQ] @nf2_ch_no
nf2_ch_scan:
LDB r3,r8,0
CMP r3,r0
JMP[EQ] @nf2_ch_yes
MOVI r4,47
CMP r3,r4
JMP[EQ] @nf2_ch_no
ADD r8,r8,r13
JMP @nf2_ch_scan
nf2_ch_yes:
MOVI r1,1
RET
nf2_ch_no:
MOVI r1,0
RET

; nfs_stat: r1=path -> r1=size r2=dir r3=found
nfs_stat:
ST r15,r14,0
ADD r14,r14,r13
CALL @nfs_find
CMP r1,r0
JMP[EQ] @nfs_st_none
LD r2,r1,#NF_E_SIZE
LD r3,r1,#NF_E_DIR
MOVI r4,1
ADD r1,r2,r0
ADD r2,r3,r0
ADD r3,r4,r0
JMP @nfs_st_done
nfs_st_none:
MOVI r1,0
MOVI r2,0
MOVI r3,0
nfs_st_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; nfs_is_dir: r1=path -> r1=1/0
nfs_is_dir:
ST r15,r14,0
ADD r14,r14,r13
CALL @nfs_find
CMP r1,r0
JMP[EQ] @nfs_id_n
LD r1,r1,#NF_E_DIR
JMP @nfs_id_d
nfs_id_n:
MOVI r1,0
nfs_id_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; nfs_readdir: r1=dir r2=index -> r1=entry r2=name ptr r3=size r4=dir
nfs_readdir:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_NF_DIRP
ST r2,r0,#W_NF_IDX
ST r0,r0,#W_NF_SCAN
ST r0,r0,#W_NF_COUNT
nfs_rd_loop:
LD r3,r0,#W_NF_SCAN
MOVI r4,#NFS_MAX
CMP r3,r4
JMP[GE] @nfs_rd_none
MOVI r4,#NF_E_SZ
MUL r4,r3,r4
LA r5,#NFS_BASE
ADDI r5,r5,8
ADD r4,r4,r5
ST r4,r0,#W_NF_TMP2
LD r5,r4,#NF_E_USED
CMP r5,r0
JMP[EQ] @nfs_rd_next
ADDI r1,r4,#NF_E_PATH
SHL r1,r1,2
LD r2,r0,#W_NF_DIRP
CALL @nf2_child
CMP r1,r0
JMP[EQ] @nfs_rd_next
LD r3,r0,#W_NF_COUNT
LD r4,r0,#W_NF_IDX
CMP r3,r4
JMP[EQ] @nfs_rd_found
ADD r3,r3,r13
ST r3,r0,#W_NF_COUNT
nfs_rd_next:
LD r3,r0,#W_NF_SCAN
ADD r3,r3,r13
ST r3,r0,#W_NF_SCAN
JMP @nfs_rd_loop
nfs_rd_found:
LD r4,r0,#W_NF_TMP2
LD r5,r4,#NF_E_SIZE
LD r6,r4,#NF_E_DIR
ADDI r2,r4,#NF_E_PATH
SHL r2,r2,2
ADD r1,r4,r0
ADD r3,r5,r0
ADD r4,r6,r0
JMP @nfs_rd_done
nfs_rd_none:
MOVI r1,0
nfs_rd_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; nfs_rename: r1=old r2=new -> r1=1/0 (file rename; directory children not rewritten)
nfs_rename:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_NF_OLD
ST r2,r0,#W_NF_NEW
CALL @nfs_find
CMP r1,r0
JMP[EQ] @nfs_rn_no
ST r1,r0,#W_NF_TMP2
LD r1,r0,#W_NF_NEW
ST r1,r0,#W_NF_PATH
CALL @nfs_find
CMP r1,r0
JMP[NE] @nfs_rn_no
LD r2,r0,#W_NF_TMP2
ADDI r1,r2,#NF_E_PATH
SHL r1,r1,2
LD r2,r0,#W_NF_NEW
MOVI r3,31
CALL @nf2_strcpy
LD r2,r0,#W_NF_TMP2
ST r1,r2,#NF_E_PLEN
CALL @nfs_sync
MOVI r1,1
JMP @nfs_rn_done
nfs_rn_no:
MOVI r1,0
nfs_rn_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; nfs_truncate: r1=path -> r1=1/0 (size only; arena is not reclaimed)
nfs_truncate:
ST r15,r14,0
ADD r14,r14,r13
CALL @nfs_find
CMP r1,r0
JMP[EQ] @nfs_tr_no
ST r0,r1,#NF_E_SIZE
ST r1,r0,#W_NF_TMP2
CALL @nfs_sync
MOVI r1,1
JMP @nfs_tr_done
nfs_tr_no:
MOVI r1,0
nfs_tr_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- persistence over ATA primary master ---------------------------
; Snapshot v1 (the only format; nfs_load reads it):
;   LBA 16384 (one 512-byte sector, 128 ATA payload words):
;     word 0 = 0x4E465359 ("NFSY"), word 1 = image word count, word 2 = 0
;   LBA 16385..: the image as consecutive words: NFS_BASE + 0 .. count-1,
;     i.e. the 8-word NPAF header, max*16 entry words and the live arena
;     words.  count = 8 + max*16 + arena_used, max = NPAF header word 4.
; nfs_save -> r1=0 saved / -1 no ATA disk, unformatted/corrupt store, or a
; store that exceeds the NPAF capacity or the nfs_load word limit.
nfs_save:
ST r15,r14,0
ADD r14,r14,r13
CALL @ata_present
CMP r1,r0
JMP[EQ] @nsv_err
LA r1,#NFS_BASE
LD r2,r1,0
LA r3,0x4E504146
CMP r2,r3
JMP[NE] @nsv_err
LD r2,r1,2
LA r3,#NFS_CAP
CMP r2,r3
JMP[GT] @nsv_err
LD r3,r1,3
CMP r2,r3
JMP[GT] @nsv_err
LA r4,#NFS_CAP
CMP r3,r4
JMP[GT] @nsv_err
LD r3,r1,4
MOVI r4,#NFS_MAX
CMP r3,r4
JMP[NE] @nsv_err
LD r6,r1,1
CMP r6,r3
JMP[GT] @nsv_err
SHL r4,r3,4
ADDI r4,r4,8
ADD r4,r4,r2
LA r5,16001032
CMP r4,r5
JMP[GT] @nsv_err
ADDI r5,r4,127
SHR r5,r5,7
; Keep the sector count in memory: the ATA call clobbers r1..r5.
ST r5,r0,#W_DK_N
ST r0,r0,#W_DK_I
LA r1,#NFS_HDR
LA r2,0x4E465359
ST r2,r1,0
ST r4,r1,1
ST r0,r1,2
MOVI r1,#NFS_DISK_LBA
LA r2,#NFS_HDR
LA r3,@bare_table
LD r3,r3,7
CALLR r3
CMP r1,r0
JMP[EQ] @nsv_err
nsv_l:
LD r1,r0,#W_DK_I
LD r2,r0,#W_DK_N
CMP r1,r2
JMP[GE] @nsv_ok
MOVI r3,#NFS_DISK_LBA+1
ADD r1,r1,r3
LA r2,#NFS_BASE
LD r3,r0,#W_DK_I
SHL r3,r3,7
ADD r2,r2,r3
LA r3,@bare_table
LD r3,r3,7
CALLR r3
CMP r1,r0
JMP[EQ] @nsv_err
LD r1,r0,#W_DK_I
ADD r1,r1,r13
ST r1,r0,#W_DK_I
JMP @nsv_l
nsv_ok:
MOVI r1,0
JMP @nsv_d
nsv_err:
LA r1,0xFFFFFFFF
nsv_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; nfs_sync: mutation hook used by create/write/delete/rename/truncate.
; A missing disk is not an error for RAM-only callers.
nfs_sync:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,@nfs_quiet
CMP r1,r0
JMP[NE] @nsy_d
CALL @nfs_save
nsy_d:
SUB r14,r14,r13
LD r15,r14,0
RET

nfs_load:
ST r15,r14,0
ADD r14,r14,r13
CALL @ata_present
CMP r1,r0
JMP[EQ] @nld_n
MOVI r1,#NFS_DISK_LBA
LA r2,#NFS_HDR
LA r4,@bare_table
LD r4,r4,6
CALLR r4
CMP r1,r0
JMP[EQ] @nld_n
LA r1,#NFS_HDR
LD r2,r1,0
LA r3,0x4E465359
CMP r2,r3
JMP[NE] @nld_n
LD r2,r1,1
CMP r2,r0
JMP[EQ] @nld_n
LA r3,401032
CMP r2,r3
JMP[GT] @nld_n
ST r2,r0,#W_DK_C
ADDI r2,r2,127
SHR r2,r2,7
ST r2,r0,#W_DK_N
ST r0,r0,#W_DK_I
nld_l:
LD r1,r0,#W_DK_I
LD r2,r0,#W_DK_N
CMP r1,r2
JMP[GE] @nld_y
MOVI r3,#NFS_DISK_LBA+1
ADD r1,r1,r3
LA r2,#NFS_BASE
LD r3,r0,#W_DK_I
SHL r3,r3,7
ADD r2,r2,r3
LA r4,@bare_table
LD r4,r4,6
CALLR r4
CMP r1,r0
JMP[EQ] @nld_n
LD r1,r0,#W_DK_I
ADD r1,r1,r13
ST r1,r0,#W_DK_I
JMP @nld_l
nld_y:
; The outer header is not enough: the loaded NPAF image must have a sane
; header and its arena/limit must account for every word nfs_save wrote.
; NFS_MAX is part of the on-disk layout (entry table size), so a snapshot
; from a differently configured build is rejected rather than parsed.
LA r1,#NFS_BASE
LD r2,r1,0
LA r3,0x4E504146
CMP r2,r3
JMP[NE] @nld_n
LD r2,r1,4
MOVI r3,#NFS_MAX
CMP r2,r3
JMP[NE] @nld_n
LD r3,r1,2
LD r4,r1,3
CMP r3,r4
JMP[GT] @nld_n
LA r5,#NFS_CAP
CMP r4,r5
JMP[GT] @nld_n
SHL r5,r2,4
ADDI r5,r5,8
ADD r5,r5,r3
LD r6,r0,#W_DK_C
CMP r5,r6
JMP[NE] @nld_n
MOVI r1,1
JMP @nld_d
nld_n:
MOVI r1,0
nld_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; Nonzero suppresses mutation-triggered snapshots during a bulk seed; the
; caller clears it and performs one nfs_save.
nfs_quiet:
.word 0

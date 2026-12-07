; nbundle.nas - NaN-native nhost bundle writer (replaces tools/nhost_bundle.awk).
;
; File table: [count] then per file name_ptr, name_len, data_ptr, data_len
; (text is one character per word, names are normalized paths).
;
; nbundle_run:
;   r1=table r2=main index r3=out chars r4=out capacity
;   r5=path scratch r6=path capacity r7=line scratch r8=line capacity
;   r9=seen array (one word per file)
;   -> r1=output length, r2=error
;
; Output: ";@MAIN <main>", then for each reachable file in DFS pre-order,
; ";@FILE <path>" followed by the file text verbatim.  Duplicate paths are
; emitted once.  Include paths are dir+include normalized ('.', '..').
.equ NB_TAB     0xF0830
.equ NB_OUT     0xF0831
.equ NB_CAP     0xF0832
.equ NB_LEN     0xF0833
.equ NB_ERR     0xF0834
.equ NB_PATH    0xF0835
.equ NB_PATHCAP 0xF0836
.equ NB_LINE    0xF0837
.equ NB_LINECAP 0xF0838
.equ NB_SEEN    0xF0839
.equ NB_MAIN    0xF083A
.equ NB_RAW     0xF083B
.equ NB_RAWCAP  0xF083C
.equ NB_NINC    0xF083D
.equ NB_CUR     0xF083E
.equ NB_TMP     0xF083F
.equ NB_TMP2    0xF0880
.equ NB_DATA    0xF0881
.equ NB_DATALEN 0xF0882
.equ NB_PEND    0xF0883
.equ NB_INCS    0xF0840

; ---- nbundle_run
nbundle_run:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NB_TAB
  ST r3,r0,#NB_OUT
  ST r4,r0,#NB_CAP
  ST r5,r0,#NB_PATH
  ST r6,r0,#NB_PATHCAP
  ST r7,r0,#NB_LINE
  ST r8,r0,#NB_LINECAP
  ST r9,r0,#NB_SEEN
  ST r2,r0,#NB_MAIN
  ST r0,r0,#NB_LEN
  ST r0,r0,#NB_ERR
  ST r0,r0,#NB_NINC
  ADD r1,r5,r0
  ; raw scratch shares the path buffer half
  ADD r1,r5,r0
  LD r2,r0,#NB_PATHCAP
  SHR r2,r2,1
  ADD r2,r5,r2
  ST r2,r0,#NB_RAW
  LD r2,r0,#NB_PATHCAP
  SHR r2,r2,1
  ST r2,r0,#NB_RAWCAP

  ; ;@MAIN
  LA r1,@nb_s_main
  MOVI r2,7
  CALL @nb_puts
  ; main name
  LD r1,r0,#NB_MAIN
  CALL @nb_entry
  ADD r1,r2,r0
  ADD r2,r3,r0
  CALL @nb_puts
  MOVI r1,10
  CALL @nb_putc
  ; walk
  LD r1,r0,#NB_MAIN
  CALL @nb_file
  LD r1,r0,#NB_LEN
  LD r2,r0,#NB_ERR
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- nb_entry: r1=index -> r2=name ptr r3=name len r4=data ptr r5=data len
nb_entry:
  LD r6,r0,#NB_TAB
  MOVI r7,4
  MUL r7,r1,r7
  ADD r6,r6,r7
  ADD r6,r6,r13
  LD r2,r6,0
  LD r3,r6,1
  LD r4,r6,2
  LD r5,r6,3
  RET

; ---- nb_file: r1=index
nb_file:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ; seen?
  LD r2,r0,#NB_SEEN
  ADD r2,r2,r1
  LD r3,r2,0
  CMP r3,r0
  JMP[NE] @nbf_done
  MOVI r3,1
  ST r3,r2,0

  CALL @nb_entry
  ST r2,r0,#NB_TMP
  ST r4,r0,#NB_DATA
  ST r5,r0,#NB_DATALEN

  ; ;@FILE <name>\n
  LA r1,@nb_s_file
  MOVI r2,7
  CALL @nb_puts
  LD r3,r0,#NB_TMP
  CALL @nb_name_len2
  ADD r1,r3,r0
  CALL @nb_puts
  MOVI r1,10
  CALL @nb_putc

  ; file text verbatim
  LD r10,r0,#NB_DATA
  LD r5,r0,#NB_DATALEN
  ADD r11,r10,r5
  ADD r1,r10,r0
  ADD r2,r11,r0
  SUB r2,r2,r1
  CALL @nb_puts

  ; dir = name up to and including the last '/', packed
  LD r3,r0,#NB_TMP
  CALL @nb_name_len2
  MOVI r6,0
  MOVI r7,0
nbf_dir:
  CMP r6,r2
  JMP[GE] @nbf_dir_done
  ADD r8,r3,r6
  LD r9,r8,0
  MOVI r1,47
  CMP r9,r1
  JMP[NE] @nbf_dir_next
  ADD r7,r6,r13
nbf_dir_next:
  ADD r6,r6,r13
  JMP @nbf_dir
nbf_dir_done:
  SHL r6,r7,16
  MOVI r1,65535
  BOOL.8 r7,r3,r1
  BOOL.14 r12,r6,r7

  ; scan includes
  ST r0,r0,#NB_NINC
  ADD r9,r10,r0
nbf_scan:
  CMP r9,r11
  JMP[GE] @nbf_recurse
  ADD r1,r9,r0
  ADD r2,r11,r0
  LD r3,r0,#NB_LINE
  LD r4,r0,#NB_LINECAP
  CALL @nb_line
  ST r1,r0,#NB_CUR
  LD r1,r0,#NB_LINE
  ADD r3,r12,r0
  CALL @nb_scan_include
  LD r4,r0,#NB_ERR
  CMP r4,r0
  JMP[NE] @nbf_done
  CMP r2,r0
  JMP[EQ] @nbf_scan_next
  LD r4,r0,#NB_NINC
  LA r5,#NB_INCS
  ADD r5,r5,r4
  ST r1,r5,0
  ADD r4,r4,r13
  ST r4,r0,#NB_NINC
nbf_scan_next:
  LD r9,r0,#NB_CUR
  JMP @nbf_scan

nbf_recurse:
  MOVI r11,0
nbf_rec:
  LD r1,r0,#NB_NINC
  CMP r11,r1
  JMP[GE] @nbf_done
  LA r2,#NB_INCS
  ADD r2,r2,r11
  LD r1,r2,0
  CALL @nb_file
  LD r1,r0,#NB_ERR
  CMP r1,r0
  JMP[NE] @nbf_done
  ADD r11,r11,r13
  JMP @nbf_rec

nbf_done:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; nb_name_len2: r3=name ptr -> r2=name len (also r4=data ptr, r5=data len)
nb_name_len2:
  JMP @nb_lookup_name

; nb_lookup_name: r3=name ptr -> r2=len, r4=data ptr, r5=data len
nb_lookup_name:
  LD r6,r0,#NB_TAB
  LD r7,r6,0
  MOVI r8,0
nbl_l:
  CMP r8,r7
  JMP[GE] @nbl_miss
  MOVI r1,4
  MUL r1,r8,r1
  ADD r1,r1,r6
  ADD r1,r1,r13
  LD r9,r1,0
  CMP r9,r3
  JMP[NE] @nbl_next
  LD r2,r1,1
  LD r4,r1,2
  LD r5,r1,3
  RET
nbl_next:
  ADD r8,r8,r13
  JMP @nbl_l
nbl_miss:
  MOVI r2,0
  RET

; ---- nb_scan_include: r1=line r2=len r3=dir packed
;      -> r1=index or -1, r2=1 if .include line else 0
nb_scan_include:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ADD r10,r1,r0
  ADD r11,r2,r0
  ADD r12,r3,r0
  ; trim leading
  MOVI r4,0
nsi_lt:
  CMP r4,r11
  JMP[GE] @nsi_miss
  ADD r5,r10,r4
  LD r5,r5,0
  MOVI r6,32
  CMP r5,r6
  JMP[EQ] @nsi_ltn
  MOVI r6,9
  CMP r5,r6
  JMP[NE] @nsi_lt_done
nsi_ltn:
  ADD r4,r4,r13
  JMP @nsi_lt
nsi_lt_done:
  ADD r8,r11,r0
nsi_rt:
  CMP r8,r4
  JMP[LE] @nsi_miss
  SUB r9,r8,r13
  ADD r5,r10,r9
  LD r5,r5,0
  MOVI r6,32
  CMP r5,r6
  JMP[EQ] @nsi_rtn
  MOVI r6,9
  CMP r5,r6
  JMP[NE] @nsi_trimmed
nsi_rtn:
  ADD r8,r9,r0
  JMP @nsi_rt
nsi_trimmed:
  ; comment-only / too short
  ADD r5,r10,r4
  LD r5,r5,0
  MOVI r6,59
  CMP r5,r6
  JMP[EQ] @nsi_miss
  MOVI r6,9
  SUB r7,r8,r4
  CMP r7,r6
  JMP[LT] @nsi_miss
  ; ".include"
  ADD r5,r10,r4
  LD r6,r5,0
  MOVI r7,46
  CMP r6,r7
  JMP[NE] @nsi_miss
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,105
  CMP r6,r7
  JMP[NE] @nsi_miss
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,110
  CMP r6,r7
  JMP[NE] @nsi_miss
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,99
  CMP r6,r7
  JMP[NE] @nsi_miss
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,108
  CMP r6,r7
  JMP[NE] @nsi_miss
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,117
  CMP r6,r7
  JMP[NE] @nsi_miss
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,100
  CMP r6,r7
  JMP[NE] @nsi_miss
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,101
  CMP r6,r7
  JMP[NE] @nsi_miss
  ; whitespace after ".include"
  ADD r5,r5,r13
  SUB r6,r5,r10
  CMP r6,r8
  JMP[GE] @nsi_miss
  LD r7,r5,0
  MOVI r1,32
  CMP r7,r1
  JMP[EQ] @nsi_skip
  MOVI r1,9
  CMP r7,r1
  JMP[NE] @nsi_miss
nsi_skip:
  ADD r5,r5,r13
  SUB r6,r5,r10
  CMP r6,r8
  JMP[GE] @nsi_miss
  LD r7,r5,0
  MOVI r1,32
  CMP r7,r1
  JMP[EQ] @nsi_skip
  MOVI r1,9
  CMP r7,r1
  JMP[EQ] @nsi_skip
  MOVI r1,34
  CMP r7,r1
  JMP[NE] @nsi_miss
  ; pstart = index after quote
  ADD r6,r6,r13
  CMP r6,r8
  JMP[GE] @nsi_miss
  ST r6,r0,#NB_TMP2
  ADD r5,r10,r6
nsi_scan:
  SUB r6,r5,r10
  CMP r6,r8
  JMP[GE] @nsi_pend
  LD r7,r5,0
  MOVI r1,34
  CMP r7,r1
  JMP[EQ] @nsi_pend
  ADD r5,r5,r13
  JMP @nsi_scan
nsi_pend:
  SUB r7,r5,r10
  ST r7,r0,#NB_PEND
  ; raw = dir + include
  ADD r6,r12,r0
  MOVI r1,65535
  BOOL.8 r8,r6,r1
  SHR r9,r6,16
  LD r2,r0,#NB_RAW
  LD r3,r0,#NB_RAWCAP
  CMP r9,r3
  JMP[GE] @nsi_ovf
  MOVI r4,0
nsi_cd:
  CMP r4,r9
  JMP[GE] @nsi_cd_done
  ADD r5,r8,r4
  LD r6,r5,0
  ADD r5,r2,r4
  ST r6,r5,0
  ADD r4,r4,r13
  JMP @nsi_cd
nsi_cd_done:
  LD r5,r0,#NB_TMP2
  LD r7,r0,#NB_PEND
  SUB r6,r7,r5
  ADD r8,r9,r6
  CMP r8,r3
  JMP[GE] @nsi_ovf
  LD r2,r0,#NB_RAW
  ADD r2,r2,r9
  LD r3,r0,#NB_TMP2
  ADD r3,r10,r3
  MOVI r4,0
nsi_ci:
  CMP r4,r6
  JMP[GE] @nsi_norm
  ADD r5,r3,r4
  LD r7,r5,0
  ADD r5,r2,r4
  ST r7,r5,0
  ADD r4,r4,r13
  JMP @nsi_ci
nsi_norm:
  LD r1,r0,#NB_RAW
  ADD r2,r8,r0
  LD r3,r0,#NB_PATH
  LD r4,r0,#NB_PATHCAP
  CALL @nb_norm
  MOVI r2,65535
  SHL r2,r2,16
  MOVI r3,65535
  BOOL.14 r2,r2,r3
  CMP r1,r2
  JMP[EQ] @nsi_ovf
  ADD r2,r1,r0
  LD r1,r0,#NB_PATH
  CALL @nb_find
  MOVI r2,65535
  SHL r2,r2,16
  MOVI r3,65535
  BOOL.14 r2,r2,r3
  CMP r1,r2
  JMP[EQ] @nsi_missing
  MOVI r2,1
  JMP @nsi_ret
nsi_ovf:
  MOVI r1,1
  ST r1,r0,#NB_ERR
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
  MOVI r2,1
  JMP @nsi_ret
nsi_missing:
  MOVI r1,2
  ST r1,r0,#NB_ERR
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
  MOVI r2,1
  JMP @nsi_ret
nsi_miss:
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
  MOVI r2,0
nsi_ret:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- nb_find: r1=name ptr r2=len -> r1=index or -1
nb_find:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  LD r3,r0,#NB_TAB
  LD r4,r3,0
  MOVI r5,0
nbf_l:
  CMP r5,r4
  JMP[GE] @nbf_miss
  MOVI r7,4
  MUL r7,r5,r7
  ADD r7,r7,r3
  ADD r7,r7,r13
  LD r8,r7,0
  LD r9,r7,1
  CMP r9,r2
  JMP[NE] @nbf_next
  MOVI r10,0
nbf_c:
  CMP r10,r2
  JMP[GE] @nbf_hit
  ADD r11,r1,r10
  LD r12,r11,0
  ADD r11,r8,r10
  LD r11,r11,0
  CMP r12,r11
  JMP[NE] @nbf_next
  ADD r10,r10,r13
  JMP @nbf_c
nbf_hit:
  ADD r1,r5,r0
  JMP @nbf_restore
nbf_next:
  ADD r5,r5,r13
  JMP @nbf_l
nbf_miss:
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
nbf_restore:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- nb_norm: r1=src r2=len r3=dst r4=cap -> r1=out len or -1
nb_norm:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ADD r10,r1,r0
  ADD r11,r2,r0
  ADD r12,r3,r0
  ADD r9,r4,r0
  MOVI r5,0
  MOVI r6,0
nn_loop:
  CMP r6,r11
  JMP[GE] @nn_done
  ADD r8,r6,r0
  MOVI r7,0
nn_scan:
  CMP r6,r11
  JMP[GE] @nn_seg
  ADD r1,r10,r6
  LD r1,r1,0
  MOVI r2,47
  CMP r1,r2
  JMP[EQ] @nn_seg
  ADD r6,r6,r13
  ADD r7,r7,r13
  JMP @nn_scan
nn_seg:
  CMP r7,r0
  JMP[EQ] @nn_next
  MOVI r1,1
  CMP r7,r1
  JMP[NE] @nn_dd
  ADD r1,r10,r8
  LD r1,r1,0
  MOVI r2,46
  CMP r1,r2
  JMP[EQ] @nn_next
nn_dd:
  MOVI r1,2
  CMP r7,r1
  JMP[NE] @nn_app
  ADD r1,r10,r8
  LD r1,r1,0
  MOVI r2,46
  CMP r1,r2
  JMP[NE] @nn_app
  ADD r1,r10,r8
  LD r1,r1,1
  MOVI r2,46
  CMP r1,r2
  JMP[NE] @nn_app
  CMP r5,r0
  JMP[EQ] @nn_next
  ADD r1,r5,r0
nn_pop:
  CMP r1,r0
  JMP[EQ] @nn_pop0
  SUB r1,r1,r13
  ADD r2,r12,r1
  LD r2,r2,0
  MOVI r3,47
  CMP r2,r3
  JMP[EQ] @nn_pop_slash
  JMP @nn_pop
nn_pop_slash:
  ADD r5,r1,r0
  JMP @nn_next
nn_pop0:
  MOVI r5,0
  JMP @nn_next
nn_app:
  ADD r1,r5,r7
  CMP r5,r0
  JMP[EQ] @nn_need
  ADD r1,r1,r13
nn_need:
  CMP r1,r9
  JMP[GT] @nn_ovf
  CMP r5,r0
  JMP[EQ] @nn_cp_setup
  ADD r2,r12,r5
  MOVI r1,47
  ST r1,r2,0
  ADD r5,r5,r13
nn_cp_setup:
  MOVI r1,0
nn_cp:
  CMP r1,r7
  JMP[GE] @nn_next
  ADD r2,r10,r8
  ADD r2,r2,r1
  LD r2,r2,0
  ADD r3,r12,r5
  ST r2,r3,0
  ADD r1,r1,r13
  ADD r5,r5,r13
  JMP @nn_cp
nn_next:
  CMP r6,r11
  JMP[GE] @nn_done
  ADD r6,r6,r13
  JMP @nn_loop
nn_done:
  ADD r1,r5,r0
  JMP @nn_ret
nn_ovf:
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
nn_ret:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- nb_line: r1=cur r2=end r3=buf r4=cap -> r1=newcur r2=len
nb_line:
  ST r15,r14,0
  ADD r14,r14,r13
  ADD r9,r3,r0
  MOVI r5,0
nbl_l2:
  CMP r1,r2
  JMP[GE] @nbl_done2
  LD r7,r1,0
  ADD r1,r1,r13
  MOVI r8,10
  CMP r7,r8
  JMP[EQ] @nbl_done2
  CMP r5,r4
  JMP[GE] @nbl_l2
  ADD r8,r9,r5
  ST r7,r8,0
  ADD r5,r5,r13
  JMP @nbl_l2
nbl_done2:
  ADD r2,r5,r0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- nb_putc r1=char
nb_putc:
  ST r3,r14,0
  ADD r14,r14,r13
  ST r4,r14,0
  ADD r14,r14,r13
  ST r8,r14,0
  ADD r14,r14,r13
  ST r9,r14,0
  ADD r14,r14,r13
  LD r2,r0,#NB_LEN
  LD r3,r0,#NB_CAP
  CMP r2,r3
  JMP[GE] @nbp_ovf
  LD r4,r0,#NB_OUT
  ADD r4,r4,r2
  ST r1,r4,0
  ADD r2,r2,r13
  ST r2,r0,#NB_LEN
  JMP @nbp_ret
nbp_ovf:
  MOVI r1,1
  ST r1,r0,#NB_ERR
nbp_ret:
  SUB r14,r14,r13
  LD r9,r14,0
  SUB r14,r14,r13
  LD r8,r14,0
  SUB r14,r14,r13
  LD r4,r14,0
  SUB r14,r14,r13
  LD r3,r14,0
  RET

; ---- nb_puts r1=ptr r2=len
nb_puts:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ADD r10,r1,r0
  ADD r11,r2,r0
  MOVI r9,0
nbp_l:
  CMP r9,r11
  JMP[GE] @nbp_done
  ADD r1,r10,r9
  LD r1,r1,0
  CALL @nb_putc
  LD r2,r0,#NB_ERR
  CMP r2,r0
  JMP[NE] @nbp_done
  ADD r9,r9,r13
  JMP @nbp_l
nbp_done:
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

nb_s_main:
 .word 59,64,77,65,73,78,32
nb_s_file:
 .word 59,64,70,73,76,69,32

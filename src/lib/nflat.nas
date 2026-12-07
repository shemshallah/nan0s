; nflat.nas - NaN-native .include flattener (replaces tools/nflat.awk).
;
; File table (word addresses; text is one character per word):
;   [count]
;   per file: name_ptr, name_len, data_ptr, data_len
;
; nflat_run:
;   r1=table r2=main index r3=out chars r4=out capacity
;   r5=path scratch r6=path capacity r7=line scratch r8=line capacity
;   -> r1=output length, r2=error (0 ok, 1 overflow, 2 missing include)
;
; The result is the same text nflat.awk produces: lines with comments
; stripped and blank lines removed, each include replaced by the included
; file's flattened text.  CRLF is accepted.
;
; State lives in the LDS/STS bank so `LD/ST #NF_*` stay 16-bit immediates.
.equ NF_TAB     0xF0800
.equ NF_OUT     0xF0801
.equ NF_CAP     0xF0802
.equ NF_LEN     0xF0803
.equ NF_ERR     0xF0804
.equ NF_PATH    0xF0805
.equ NF_PATHCAP 0xF0806
.equ NF_LINE    0xF0807
.equ NF_LINECAP 0xF0808
.equ NF_TMP     0xF0809
.equ NF_LEN2    0xF080A
.equ NF_ENTRY   0xF080B
.equ NF_INC     0xF080C

; ---- nflat_run
nflat_run:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NF_TAB
  ST r3,r0,#NF_OUT
  ST r4,r0,#NF_CAP
  ST r5,r0,#NF_PATH
  ST r6,r0,#NF_PATHCAP
  ST r7,r0,#NF_LINE
  ST r8,r0,#NF_LINECAP
  ST r0,r0,#NF_LEN
  ST r0,r0,#NF_ERR
  ADD r1,r2,r0
  CALL @nflat_file
  LD r1,r0,#NF_LEN
  LD r2,r0,#NF_ERR
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- nflat_file: r1 = file index.  Recurses at .include.
nflat_file:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13

  ; entry = tab + 1 + index*4
  LD r2,r0,#NF_TAB
  MOVI r3,4
  MUL r1,r1,r3
  ADD r2,r2,r1
  ADD r2,r2,r13
  LD r3,r2,0          ; name ptr
  LD r4,r2,1          ; name len
  LD r10,r2,2         ; data ptr
  LD r5,r2,3          ; data len
  ADD r11,r10,r5      ; end

  ; dir = name up to and including the last '/', packed (len<<16)|ptr
  MOVI r6,0
  MOVI r7,0
nf_dir:
  CMP r6,r4
  JMP[GE] @nf_dir_done
  ADD r8,r3,r6
  LD r9,r8,0
  MOVI r1,47
  CMP r9,r1
  JMP[NE] @nf_dir_next
  ADD r7,r6,r13
nf_dir_next:
  ADD r6,r6,r13
  JMP @nf_dir
nf_dir_done:
  SHL r6,r7,16
  MOVI r1,65535
  BOOL.8 r7,r3,r1
  BOOL.14 r12,r6,r7

; ---- per-line loop
ff_loop:
  LD r1,r0,#NF_ERR
  CMP r1,r0
  JMP[NE] @ff_done

  ADD r1,r10,r0
  ADD r2,r11,r0
  LD r3,r0,#NF_LINE
  LD r4,r0,#NF_LINECAP
  CALL @nflat_line
  ADD r10,r1,r0       ; new cursor
  ST r2,r0,#NF_TMP    ; line length
  ST r3,r14,0          ; eof flag (per recursion level)
  ADD r14,r14,r13

  ; strip trailing CR
  CMP r2,r0
  JMP[EQ] @ff_after_line
  ADD r4,r3,r0        ; (reuse) not needed
  LD r5,r0,#NF_LINE
  SUB r6,r2,r13
  ADD r5,r5,r6
  LD r6,r5,0
  MOVI r7,13
  CMP r6,r7
  JMP[NE] @ff_after_line
  SUB r2,r2,r13
  ST r2,r0,#NF_TMP

ff_after_line:
  ; trim leading spaces/tabs
  LD r2,r0,#NF_TMP     ; len
  LD r3,r0,#NF_LINE    ; buf
  MOVI r4,0            ; start
ff_ltrim:
  CMP r4,r2
  JMP[GE] @ff_blank
  ADD r5,r3,r4
  LD r6,r5,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @ff_ltrim_next
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @ff_ltrim_done
ff_ltrim_next:
  ADD r4,r4,r13
  JMP @ff_ltrim
ff_ltrim_done:
  ; trim trailing spaces/tabs
  ADD r8,r2,r0          ; end
ff_rtrim:
  CMP r8,r4
  JMP[LE] @ff_blank
  SUB r9,r8,r13
  ADD r5,r3,r9
  LD r6,r5,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @ff_rtrim_next
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @ff_trimmed
ff_rtrim_next:
  ADD r8,r9,r0
  JMP @ff_rtrim
ff_trimmed:
  ; empty -> next line
  CMP r4,r8
  JMP[GE] @ff_next

  ; comment-only -> next line
  ADD r5,r3,r4
  LD r6,r5,0
  MOVI r7,59
  CMP r6,r7
  JMP[EQ] @ff_next

  ; .include check
  MOVI r5,9
  SUB r6,r8,r4
  CMP r6,r5
  JMP[LT] @ff_code
  ADD r5,r3,r4
  LD r6,r5,0
  MOVI r7,46
  CMP r6,r7
  JMP[NE] @ff_code
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,105
  CMP r6,r7
  JMP[NE] @ff_code
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,110
  CMP r6,r7
  JMP[NE] @ff_code
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,99
  CMP r6,r7
  JMP[NE] @ff_code
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,108
  CMP r6,r7
  JMP[NE] @ff_code
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,117
  CMP r6,r7
  JMP[NE] @ff_code
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,100
  CMP r6,r7
  JMP[NE] @ff_code
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,101
  CMP r6,r7
  JMP[NE] @ff_code
  ; after ".include" require whitespace then a quote
  ADD r5,r5,r13
  LD r6,r5,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @ff_inc_skip
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @ff_code
ff_inc_skip:
  ADD r5,r5,r13
  CMP r5,r3
  JMP[LT] @ff_code_abs
  ; bounds: index of r5 in line = r5-r3
  SUB r6,r5,r3
  CMP r6,r8
  JMP[GE] @ff_code
  LD r6,r5,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @ff_inc_skip
  MOVI r7,9
  CMP r6,r7
  JMP[EQ] @ff_inc_skip
ff_code_abs:
  ; expect '"'
  SUB r6,r5,r3
  CMP r6,r8
  JMP[GE] @ff_code
  LD r7,r5,0
  MOVI r1,34
  CMP r7,r1
  JMP[NE] @ff_code
  ; pstart = index after quote
  ADD r6,r6,r13
  CMP r6,r8
  JMP[GE] @ff_code
  ST r6,r0,#NF_INC    ; pstart
  ; scan to closing quote
  ADD r5,r3,r6
ff_inc_scan:
  SUB r6,r5,r3
  CMP r6,r8
  JMP[GE] @ff_inc_end
  LD r7,r5,0
  MOVI r1,34
  CMP r7,r1
  JMP[EQ] @ff_inc_end
  ADD r5,r5,r13
  JMP @ff_inc_scan
ff_inc_end:
  SUB r7,r5,r3
  ST r7,r0,#NF_ENTRY   ; pend
  ; build dir + include in NF_PATH
  ADD r6,r12,r0
  MOVI r1,65535
  BOOL.8 r8,r6,r1      ; dir ptr
  SHR r9,r6,16         ; dir len
  LD r2,r0,#NF_PATH
  LD r3,r0,#NF_PATHCAP
  CMP r9,r3
  JMP[GE] @ff_err_ovf
  MOVI r4,0
ff_copy_dir:
  CMP r4,r9
  JMP[GE] @ff_copy_inc_setup
  ADD r5,r8,r4
  LD r6,r5,0
  ADD r5,r2,r4
  ST r6,r5,0
  ADD r4,r4,r13
  JMP @ff_copy_dir
ff_copy_inc_setup:
  LD r5,r0,#NF_INC     ; pstart
  LD r7,r0,#NF_ENTRY   ; pend
  SUB r6,r7,r5         ; inc len
  ADD r8,r9,r6         ; total
  CMP r8,r3
  JMP[GE] @ff_err_ovf
  LD r2,r0,#NF_LINE
  ADD r2,r2,r5
  LD r3,r0,#NF_PATH
  ADD r3,r3,r9
  MOVI r4,0
ff_copy_inc:
  CMP r4,r6
  JMP[GE] @ff_inc_lookup
  ADD r5,r2,r4
  LD r7,r5,0
  ADD r5,r3,r4
  ST r7,r5,0
  ADD r4,r4,r13
  JMP @ff_copy_inc
ff_inc_lookup:
  ST r8,r0,#NF_TMP     ; total path len (line len no longer needed)
  LD r1,r0,#NF_PATH
  ADD r2,r8,r0
  CALL @nflat_find
  ; -1?
  MOVI r2,65535
  SHL r2,r2,16
  MOVI r3,65535
  BOOL.14 r2,r2,r3
  CMP r1,r2
  JMP[EQ] @ff_err_missing
  CALL @nflat_file
  JMP @ff_next

; ---- ordinary code line
ff_code:
  LD r2,r0,#NF_TMP     ; len
  LD r3,r0,#NF_LINE
  ; start in r4, end in r8 (trimmed already)
  MOVI r6,0            ; quote flag
  ADD r7,r4,r0         ; i
  ADD r9,r8,r0         ; cut
ff_scan:
  CMP r7,r8
  JMP[GE] @ff_scan_done
  ADD r5,r3,r7
  LD r5,r5,0
  MOVI r1,34
  CMP r5,r1
  JMP[EQ] @ff_scan_quote
  MOVI r1,59
  CMP r5,r1
  JMP[EQ] @ff_scan_semi
  MOVI r1,92
  CMP r5,r1
  JMP[NE] @ff_scan_next
  CMP r6,r0
  JMP[EQ] @ff_scan_next
  ADD r7,r7,r13        ; skip escaped char
ff_scan_next:
  ADD r7,r7,r13
  JMP @ff_scan
ff_scan_quote:
  CMP r6,r0
  MOVI[EQ] r6,1
  MOVI[NE] r6,0
  ADD r7,r7,r13
  JMP @ff_scan
ff_scan_semi:
  CMP r6,r0
  JMP[NE] @ff_scan_next
  ADD r9,r7,r0
  JMP @ff_scan_done
ff_scan_done:
  ; trim trailing spaces before cut
ff_ctrim:
  CMP r9,r4
  JMP[LE] @ff_next
  SUB r7,r9,r13
  ADD r5,r3,r7
  LD r5,r5,0
  MOVI r1,32
  CMP r5,r1
  JMP[EQ] @ff_ctrim_next
  MOVI r1,9
  CMP r5,r1
  JMP[NE] @ff_put
ff_ctrim_next:
  ADD r9,r7,r0
  JMP @ff_ctrim
ff_put:
  ADD r7,r3,r4
ff_put_l:
  CMP r4,r9
  JMP[GE] @ff_put_nl
  ADD r5,r3,r4
  LD r1,r5,0
  CALL @nflat_putc
  LD r2,r0,#NF_ERR
  CMP r2,r0
  JMP[NE] @ff_next
  ADD r4,r4,r13
  JMP @ff_put_l
ff_put_nl:
  MOVI r1,10
  CALL @nflat_putc
  JMP @ff_next

ff_err_ovf:
  MOVI r1,1
  ST r1,r0,#NF_ERR
  JMP @ff_next
ff_err_missing:
  MOVI r1,2
  ST r1,r0,#NF_ERR
  JMP @ff_next

ff_blank:
ff_next:
  SUB r14,r14,r13
  LD r1,r14,0          ; eof flag
  CMP r1,r0
  JMP[NE] @ff_done
  JMP @ff_loop

ff_done:
  ; NUL terminate without counting it
  LD r1,r0,#NF_LEN
  LD r2,r0,#NF_CAP
  CMP r1,r2
  JMP[GE] @ff_no_nul
  LD r3,r0,#NF_OUT
  ADD r3,r3,r1
  ST r0,r3,0
ff_no_nul:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- nflat_find: r1=name ptr r2=len -> r1=index or 0xFFFFFFFF.
nflat_find:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  LD r3,r0,#NF_TAB
  LD r4,r3,0
  MOVI r5,0
nf_l:
  CMP r5,r4
  JMP[GE] @nf_miss
  MOVI r7,4
  MUL r7,r5,r7
  ADD r7,r7,r3
  ADD r7,r7,r13
  LD r8,r7,0
  LD r9,r7,1
  CMP r9,r2
  JMP[NE] @nf_next
  MOVI r10,0
nf_c:
  CMP r10,r2
  JMP[GE] @nf_hit
  ADD r11,r1,r10
  LD r12,r11,0
  ADD r11,r8,r10
  LD r11,r11,0
  CMP r12,r11
  JMP[NE] @nf_next
  ADD r10,r10,r13
  JMP @nf_c
nf_hit:
  ADD r1,r5,r0
  JMP @nf_restore
nf_next:
  ADD r5,r5,r13
  JMP @nf_l
nf_miss:
  MOVI r1,65535
  SHL r1,r1,16
  MOVI r2,65535
  BOOL.14 r1,r1,r2
nf_restore:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- nflat_line: r1=cur r2=end r3=buf r4=cap
;      -> r1=new cur r2=len r3=eof flag
nflat_line:
  ST r15,r14,0
  ADD r14,r14,r13
  ADD r9,r3,r0
  MOVI r5,0
  MOVI r6,0
nl_l:
  CMP r1,r2
  JMP[GE] @nl_eof
  LD r7,r1,0
  ADD r1,r1,r13
  MOVI r8,10
  CMP r7,r8
  JMP[EQ] @nl_done
  CMP r5,r4
  JMP[GE] @nl_l
  ADD r8,r9,r5
  ST r7,r8,0
  ADD r5,r5,r13
  JMP @nl_l
nl_eof:
  MOVI r6,1
nl_done:
  ADD r2,r5,r0
  ADD r3,r6,r0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- nflat_putc: r1=char; appends to NF_OUT.
nflat_putc:
  ST r3,r14,0
  ADD r14,r14,r13
  ST r4,r14,0
  ADD r14,r14,r13
  ST r8,r14,0
  ADD r14,r14,r13
  ST r9,r14,0
  ADD r14,r14,r13
  LD r2,r0,#NF_LEN
  LD r3,r0,#NF_CAP
  CMP r2,r3
  JMP[GE] @np_ovf
  LD r4,r0,#NF_OUT
  ADD r4,r4,r2
  ST r1,r4,0
  ADD r2,r2,r13
  ST r2,r0,#NF_LEN
  JMP @np_restore
np_ovf:
  MOVI r1,1
  ST r1,r0,#NF_ERR
np_restore:
  SUB r14,r14,r13
  LD r9,r14,0
  SUB r14,r14,r13
  LD r8,r14,0
  SUB r14,r14,r13
  LD r4,r14,0
  SUB r14,r14,r13
  LD r3,r14,0
  RET

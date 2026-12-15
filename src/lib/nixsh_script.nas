; nixsh_script.nas - NANIX shell script mode (source/if/while/for/case/fn).
;
; Included by src/nix/nixsh.nas after its equ block.  Execution model:
; a script range [start,end) of byte offsets in the current buffer
; (SG_BUF) is walked segment by segment (LF or ';' separated, quotes
; honoured).  Compound statements locate their matching terminator with
; a depth-counting scan, then execute the chosen sub-range recursively.
; Simple statements are copied to FNB and run through nx_run, so all
; existing builtins, pipelines and redirections keep working unchanged.
; All cross-call state lives in the SS_* globals / SG block; nothing is
; kept in registers across a CALL (shell callees reuse frame words).
;
; Entry points:
;   nx_script_file  r1=buf byte r2=len -> r1=status
;   nx_scr_exec     r1=start r2=end (offsets in SG_BUF) -> r1=status
;
; Condition evaluation uses NX_STATUS: nx_ss_eval clears it, runs the
; condition text through nx_run, and reads it back.  true/false/test set
; it; other commands leave it 0 (success), which is the usual case.
;
; Segment/statement limits (v1): segments are capped at 255 bytes in
; NX_SEG0; scripts are held whole in a 32 KiB slot; source nesting <= 4;
; range nesting <= 8; functions <= 8.  Pattern segments are `PAT)` with
; `|` alternatives and `*` wildcard; a space before ')' is tolerated.

; ---------------------------------------------------------------------------
; 
; nx_streqb: byte-string compare (both operands are byte addresses).
; r1, r2 = byte ptrs -> r1 = 1 equal / 0 differ.  nx_streq shifts r2 because
; its second operand is a .str word address; argument buffers are already
; byte addresses, so test needs this variant.
nx_script_streqb:
  LDB r3,r1,0
  LDB r4,r2,0
  CMP r3,r4
  JMP[NE] @nx_sb_n
  CMP r3,r0
  JMP[EQ] @nx_sb_y
  ADD r1,r1,r13
  ADD r2,r2,r13
  JMP @nx_script_streqb
nx_sb_y:
  MOVI r1,1
  RET
nx_sb_n:
  MOVI r1,0
  RET

nx_script_file: r1=buffer byte, r2=len -> r1=status.  Fresh flag state.
nx_script_file:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r12,#NX_SG
  ST r1,r12,#SG_BUF
  ST r0,r12,#SG_QUIT
  ST r0,r12,#SG_RET
  ST r0,r12,#SG_BRK
  ST r0,r12,#SG_CONT
  ST r0,r12,#SG_STATUS
  MOVI r1,0
  CALL @nx_scr_exec
  LA r12,#NX_SG
  LD r1,r12,#SG_STATUS
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nx_scr_exec: r1=start offset, r2=end offset in SG_BUF -> r1=status.
nx_scr_exec:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r12,#NX_SG
  LD r3,r12,#SG_RDEPTH
  MOVI r4,8
  CMP r3,r4
  JMP[GE] @nx_se_toodeep
  ST r1,r14,1
  ST r2,r14,2
  MOVI r4,8
  MUL r5,r3,r4
  LA r6,#NX_SRNG
  ADD r5,r5,r6
  ST r1,r5,0
  ST r2,r5,1
  ST r1,r5,2
  LD r6,r12,#SG_BUF
  ST r6,r5,3
  ADD r3,r3,r13
  ST r3,r12,#SG_RDEPTH
nx_se_loop:
  LA r12,#NX_SG
  LD r1,r12,#SG_QUIT
  CMP r1,r0
  JMP[NE] @nx_se_pop
  LD r1,r12,#SG_RET
  CMP r1,r0
  JMP[NE] @nx_se_pop
  LD r1,r12,#SG_BRK
  CMP r1,r0
  JMP[NE] @nx_se_pop
  LD r1,r12,#SG_CONT
  CMP r1,r0
  JMP[NE] @nx_se_pop
  LA r12,#NX_SG
  LD r3,r12,#SG_RDEPTH
  SUB r3,r3,r13
  MOVI r4,8
  MUL r5,r3,r4
  LA r6,#NX_SRNG
  ADD r5,r5,r6
  LD r1,r5,2
  LD r2,r5,1
  ST r1,r12,#SG_FSCAN
  ST r2,r12,#SG_FEND
  CALL @nx_ss_next
  CMP r1,r0
  JMP[EQ] @nx_se_pop
  LA r12,#NX_SG
  LD r3,r12,#SG_RDEPTH
  SUB r3,r3,r13
  MOVI r4,8
  MUL r5,r3,r4
  LA r6,#NX_SRNG
  ADD r5,r5,r6
  LD r1,r12,#SG_FSCAN
  ST r1,r5,2
  CALL @nx_ss_kw
  LA r1,#NX_CMD
  LA r2,@nx_c_then
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_se_loop
  LA r1,#NX_CMD
  LA r2,@nx_c_do
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_se_loop
  LA r1,#NX_CMD
  LA r2,@ss_kw_elif
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_se_loop
  LA r1,#NX_CMD
  LA r2,@nx_c_else
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_se_loop
  LA r1,#NX_CMD
  LA r2,@nx_c_fi
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_se_loop
  LA r1,#NX_CMD
  LA r2,@nx_c_done
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_se_loop
  LA r1,#NX_CMD
  LA r2,@ss_kw_esac
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_se_loop
  LA r1,#NX_CMD
  LA r2,@ss_kw_caseend
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_se_loop
  LA r1,#NX_CMD
  LA r2,@nx_c_if
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_if
  LA r1,#NX_CMD
  LA r2,@nx_c_while
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_while
  LA r1,#NX_CMD
  LA r2,@nx_c_for
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_for
  LA r1,#NX_CMD
  LA r2,@nx_c_case
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_se_case
  LA r1,#NX_CMD
  LA r2,@ss_kw_return
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_return
  LA r1,#NX_CMD
  LA r2,@ss_kw_break
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_break
  LA r1,#NX_CMD
  LA r2,@ss_kw_continue
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_continue
  LA r1,#NX_CMD
  LA r2,@nx_c_exit
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_exitk
  CALL @nx_ss_is_def
  CMP r1,r0
  JMP[NE] @nx_ss_funcdef
  LA r1,#NX_CMD
  CALL @nx_ss_find_fn
  CMP r1,r0
  JMP[EQ] @nx_se_simple
  ST r1,r14,3
  LA r12,#NX_SG
  LD r2,r12,#SG_RET
  ST r2,r12,#SG_SAVERET
  LD r2,r12,#SG_BRK
  ST r2,r12,#SG_SAVEBRK
  LD r2,r12,#SG_CONT
  ST r2,r12,#SG_SAVECONT
  ST r0,r12,#SG_RET
  ST r0,r12,#SG_BRK
  ST r0,r12,#SG_CONT
  LD r3,r14,3
  LD r1,r3,1
  LD r2,r3,2
  CALL @nx_scr_exec
  LA r12,#NX_SG
  LD r2,r12,#SG_SAVERET
  ST r2,r12,#SG_RET
  LD r2,r12,#SG_SAVEBRK
  ST r2,r12,#SG_BRK
  LD r2,r12,#SG_SAVECONT
  ST r2,r12,#SG_CONT
  JMP @nx_se_loop
nx_se_simple:
  LA r1,#NX_SEG0
  CALL @nx_ss_run_text
  JMP @nx_se_loop
nx_se_toodeep:
  MOVI r1,1
  ST r1,r0,#NX_STATUS
  ADDI r14,r14,-9
  LD r15,r14,0
  RET
nx_se_pop:
  LA r12,#NX_SG
  LD r3,r12,#SG_RDEPTH
  SUB r3,r3,r13
  ST r3,r12,#SG_RDEPTH
  LD r1,r12,#SG_STATUS
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nx_ss_run_text: r1=byte text -> r1=NX_STATUS.
nx_ss_run_text:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r2,#FNB
  CALL @nx_copy
  ST r0,r0,#NX_STATUS
  CALL @nx_run
  LD r1,r0,#NX_STATUS
  LA r12,#NX_SG
  ST r1,r12,#SG_STATUS
  LA r2,@g_quit
  LD r3,r2,0
  CMP r3,r0
  JMP[EQ] @nx_srt_d
  MOVI r3,1
  ST r3,r12,#SG_QUIT
nx_srt_d:
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

nx_ss_eval_cond:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r1,#NX_SCOND
  CALL @nx_ss_run_text
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nx_ss_next: next segment from SG_FSCAN..SG_FEND into NX_SEG0.
; Frameless.  r1=1 segment / 0 none.  Sets SG_SEGSTART/SEGEND.
nx_ss_next:
  LA r12,#NX_SG
  LD r8,r12,#SG_BUF
nx_sn_skip:
  LA r12,#NX_SG
  LD r1,r12,#SG_FSCAN
  LD r2,r12,#SG_FEND
  CMP r1,r2
  JMP[GE] @nx_sn_none
  ADD r3,r8,r1
  LDB r4,r3,0
  MOVI r5,32
  CMP r4,r5
  JMP[EQ] @nx_sn_skip1
  MOVI r5,9
  CMP r4,r5
  JMP[EQ] @nx_sn_skip1
  MOVI r5,10
  CMP r4,r5
  JMP[EQ] @nx_sn_skip1
  MOVI r5,13
  CMP r4,r5
  JMP[EQ] @nx_sn_skip1
  MOVI r5,35
  CMP r4,r5
  JMP[EQ] @nx_sn_comment
  MOVI r5,59
  CMP r4,r5
  JMP[NE] @nx_sn_start
  ADD r3,r3,r13
  LDB r5,r3,0
  MOVI r6,59
  CMP r5,r6
  JMP[NE] @nx_sn_skip1
  LA r2,#NX_SEG0
  MOVI r6,59
  STB r6,r2,0
  ADD r2,r2,r13
  STB r6,r2,0
  ADD r2,r2,r13
  STB r0,r2,0
  LA r12,#NX_SG
  ST r1,r12,#SG_SEGSTART
  ADD r1,r1,r13
  ADD r1,r1,r13
  ST r1,r12,#SG_SEGEND
  ST r1,r12,#SG_FSCAN
  MOVI r1,1
  RET
nx_sn_skip1:
  ADD r1,r1,r13
  LA r12,#NX_SG
  ST r1,r12,#SG_FSCAN
  JMP @nx_sn_skip
nx_sn_comment:
  ADD r1,r1,r13
nx_sn_c_l:
  LA r12,#NX_SG
  LD r2,r12,#SG_FEND
  CMP r1,r2
  JMP[GE] @nx_sn_none
  ADD r3,r8,r1
  LDB r4,r3,0
  MOVI r5,10
  CMP r4,r5
  JMP[EQ] @nx_sn_c_nl
  ADD r1,r1,r13
  JMP @nx_sn_c_l
nx_sn_c_nl:
  ADD r1,r1,r13
  LA r12,#NX_SG
  ST r1,r12,#SG_FSCAN
  JMP @nx_sn_skip
nx_sn_start:
  LA r12,#NX_SG
  ST r1,r12,#SG_SEGSTART
  MOVI r9,0
nx_sn_scan:
  LA r12,#NX_SG
  LD r2,r12,#SG_FEND
  CMP r1,r2
  JMP[GE] @nx_sn_copy
  ADD r3,r8,r1
  LDB r4,r3,0
  CMP r9,r0
  JMP[NE] @nx_sn_inq
  MOVI r5,34
  CMP r4,r5
  JMP[EQ] @nx_sn_openq
  MOVI r5,39
  CMP r4,r5
  JMP[EQ] @nx_sn_openq
  MOVI r5,10
  CMP r4,r5
  JMP[EQ] @nx_sn_copy
  MOVI r5,59
  CMP r4,r5
  JMP[EQ] @nx_sn_copy
  ADD r1,r1,r13
  JMP @nx_sn_scan
nx_sn_openq:
  ADD r9,r4,r0
  ADD r1,r1,r13
  JMP @nx_sn_scan
nx_sn_inq:
  CMP r4,r9
  JMP[NE] @nx_sn_inq_n
  MOVI r9,0
nx_sn_inq_n:
  ADD r1,r1,r13
  JMP @nx_sn_scan
nx_sn_copy:
  LA r12,#NX_SG
  LD r5,r12,#SG_SEGSTART
nx_sn_trim:
  CMP r1,r5
  JMP[LE] @nx_sn_docopy
  SUB r6,r1,r13
  ADD r3,r8,r6
  LDB r4,r3,0
  MOVI r7,32
  CMP r4,r7
  JMP[EQ] @nx_sn_trim1
  MOVI r7,9
  CMP r4,r7
  JMP[EQ] @nx_sn_trim1
  MOVI r7,13
  CMP r4,r7
  JMP[EQ] @nx_sn_trim1
  JMP @nx_sn_docopy
nx_sn_trim1:
  SUB r1,r1,r13
  JMP @nx_sn_trim
nx_sn_docopy:
  LA r12,#NX_SG
  ST r1,r12,#SG_SEGEND
  LD r2,r12,#SG_FEND
  CMP r1,r2
  JMP[GE] @nx_sn_write
  ADD r1,r1,r13
nx_sn_write:
  ST r1,r12,#SG_FSCAN
  LD r1,r12,#SG_SEGEND
  LA r12,#NX_SG
  LD r5,r12,#SG_SEGSTART
  LA r2,#NX_SEG0
  MOVI r3,0
nx_sn_wl:
  CMP r5,r1
  JMP[GE] @nx_sn_wd
  MOVI r4,255
  CMP r3,r4
  JMP[GE] @nx_sn_wd
  ADD r6,r8,r5
  LDB r7,r6,0
  STB r7,r2,0
  ADD r5,r5,r13
  ADD r2,r2,r13
  ADD r3,r3,r13
  JMP @nx_sn_wl
nx_sn_wd:
  STB r0,r2,0
  MOVI r1,1
  RET
nx_sn_none:
  MOVI r1,0
  RET

; nx_ss_kw: first token of NX_SEG0 -> NX_CMD; SG_TOKREST = rest byte ptr.
nx_ss_kw:
  LA r1,#NX_SEG0
  LA r2,#NX_CMD
  MOVI r3,0
nx_kw_l:
  LDB r4,r1,0
  CMP r4,r0
  JMP[EQ] @nx_kw_done
  MOVI r5,32
  CMP r4,r5
  JMP[EQ] @nx_kw_done
  MOVI r5,9
  CMP r4,r5
  JMP[EQ] @nx_kw_done
  STB r4,r2,0
  ADD r1,r1,r13
  ADD r2,r2,r13
  ADD r3,r3,r13
  MOVI r5,63
  CMP r3,r5
  JMP[LT] @nx_kw_l
nx_kw_done:
  STB r0,r2,0
nx_kw_skip:
  LDB r4,r1,0
  MOVI r5,32
  CMP r4,r5
  JMP[EQ] @nx_kw_skip1
  MOVI r5,9
  CMP r4,r5
  JMP[EQ] @nx_kw_skip1
  JMP @nx_kw_store
nx_kw_skip1:
  ADD r1,r1,r13
  JMP @nx_kw_skip
nx_kw_store:
  LA r12,#NX_SG
  ST r1,r12,#SG_TOKREST
  RET

; ---------------------------------------------------------------------------
; Finders.  SG_FSCAN/SG_FEND preset by caller; results in SG fields.

nx_ss_find_ifdelim:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r12,#NX_SG
  ST r0,r12,#SG_FDEPTH
  MOVI r1,2
  ST r1,r12,#SG_DELIMKW
  ST r0,r12,#SG_DELIMST
  ST r0,r12,#SG_DELIMEND
nx_fi_l:
  CALL @nx_ss_next
  CMP r1,r0
  JMP[EQ] @nx_fi_eof
  CALL @nx_ss_kw
  LA r1,#NX_CMD
  LA r2,@nx_c_while
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fi_open
  LA r1,#NX_CMD
  LA r2,@nx_c_for
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fi_open
  LA r1,#NX_CMD
  LA r2,@nx_c_if
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fi_open
  LA r1,#NX_CMD
  LA r2,@nx_c_case
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fi_open
  LA r1,#NX_CMD
  LA r2,@nx_c_fi
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fi_close
  LA r1,#NX_CMD
  LA r2,@nx_c_done
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fi_close
  LA r1,#NX_CMD
  LA r2,@ss_kw_esac
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fi_close
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  CMP r3,r0
  JMP[NE] @nx_fi_l
  LA r1,#NX_CMD
  LA r2,@ss_kw_elif
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fi_elif
  LA r1,#NX_CMD
  LA r2,@nx_c_else
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fi_else
  JMP @nx_fi_l
nx_fi_open:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  ADD r3,r3,r13
  ST r3,r12,#SG_FDEPTH
  JMP @nx_fi_l
nx_fi_close:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  CMP r3,r0
  JMP[NE] @nx_fi_dec
  LD r1,r12,#SG_SEGSTART
  ST r1,r12,#SG_FISTART
  LD r1,r12,#SG_FSCAN
  ST r1,r12,#SG_AFTER
  JMP @nx_fi_ret
nx_fi_dec:
  SUB r3,r3,r13
  ST r3,r12,#SG_FDEPTH
  JMP @nx_fi_l
nx_fi_elif:
  LA r12,#NX_SG
  LD r3,r12,#SG_DELIMKW
  MOVI r4,2
  CMP r3,r4
  JMP[NE] @nx_fi_l
  CALL @nx_fi_record
  MOVI r1,0
  LA r12,#NX_SG
  ST r1,r12,#SG_DELIMKW
  JMP @nx_fi_l
nx_fi_else:
  LA r12,#NX_SG
  LD r3,r12,#SG_DELIMKW
  MOVI r4,2
  CMP r3,r4
  JMP[NE] @nx_fi_l
  CALL @nx_fi_record
  MOVI r1,1
  LA r12,#NX_SG
  ST r1,r12,#SG_DELIMKW
  JMP @nx_fi_l
nx_fi_record:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r12,#NX_SG
  LD r1,r12,#SG_SEGSTART
  ST r1,r12,#SG_DELIMST
  LD r1,r12,#SG_FSCAN
  ST r1,r12,#SG_DELIMEND
  LA r1,#NX_SEG0
  LA r2,#NX_SDELTXT
  CALL @nx_copy
  ADDI r14,r14,-9
  LD r15,r14,0
  RET
nx_fi_eof:
  LA r12,#NX_SG
  LD r1,r12,#SG_FEND
  ST r1,r12,#SG_FISTART
  ST r1,r12,#SG_AFTER
  LD r3,r12,#SG_DELIMKW
  MOVI r4,2
  CMP r3,r4
  JMP[NE] @nx_fi_ret
  ST r1,r12,#SG_DELIMST
  ST r1,r12,#SG_DELIMEND
nx_fi_ret:
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

nx_ss_find_done:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r12,#NX_SG
  ST r0,r12,#SG_FDEPTH
nx_fd_l:
  CALL @nx_ss_next
  CMP r1,r0
  JMP[EQ] @nx_fd_eof
  CALL @nx_ss_kw
  LA r1,#NX_CMD
  LA r2,@nx_c_while
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fd_open
  LA r1,#NX_CMD
  LA r2,@nx_c_for
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fd_open
  LA r1,#NX_CMD
  LA r2,@nx_c_if
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fd_open
  LA r1,#NX_CMD
  LA r2,@nx_c_case
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fd_open
  LA r1,#NX_CMD
  LA r2,@nx_c_done
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fd_done
  LA r1,#NX_CMD
  LA r2,@nx_c_fi
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fd_close
  LA r1,#NX_CMD
  LA r2,@ss_kw_esac
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fd_close
  JMP @nx_fd_l
nx_fd_open:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  ADD r3,r3,r13
  ST r3,r12,#SG_FDEPTH
  JMP @nx_fd_l
nx_fd_close:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  CMP r3,r0
  JMP[EQ] @nx_fd_l
  SUB r3,r3,r13
  ST r3,r12,#SG_FDEPTH
  JMP @nx_fd_l
nx_fd_done:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  CMP r3,r0
  JMP[NE] @nx_fd_close
  LD r1,r12,#SG_SEGSTART
  ST r1,r12,#SG_DONE
  LD r1,r12,#SG_FSCAN
  ST r1,r12,#SG_AFTER
  JMP @nx_fd_ret
nx_fd_eof:
  LA r12,#NX_SG
  LD r1,r12,#SG_FEND
  ST r1,r12,#SG_DONE
  ST r1,r12,#SG_AFTER
nx_fd_ret:
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

nx_ss_find_caseend:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r12,#NX_SG
  ST r0,r12,#SG_FDEPTH
  ST r0,r12,#SG_CASEEND
nx_fc_l:
  CALL @nx_ss_next
  CMP r1,r0
  JMP[EQ] @nx_fc_eof
  CALL @nx_ss_kw
  LA r1,#NX_CMD
  LA r2,@ss_kw_caseend
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_sep
  LA r1,#NX_CMD
  LA r2,@nx_c_while
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_open
  LA r1,#NX_CMD
  LA r2,@nx_c_for
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_open
  LA r1,#NX_CMD
  LA r2,@nx_c_if
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_open
  LA r1,#NX_CMD
  LA r2,@nx_c_case
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_open
  LA r1,#NX_CMD
  LA r2,@ss_kw_esac
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_esac
  LA r1,#NX_CMD
  LA r2,@nx_c_fi
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_close
  LA r1,#NX_CMD
  LA r2,@nx_c_done
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_close
  JMP @nx_fc_l
nx_fc_open:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  ADD r3,r3,r13
  ST r3,r12,#SG_FDEPTH
  JMP @nx_fc_l
nx_fc_close:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  CMP r3,r0
  JMP[EQ] @nx_fc_l
  SUB r3,r3,r13
  ST r3,r12,#SG_FDEPTH
  JMP @nx_fc_l
nx_fc_sep:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  CMP r3,r0
  JMP[NE] @nx_fc_l
  LD r1,r12,#SG_SEGSTART
  ST r1,r12,#SG_CASEEND
nx_fc_to_esac:
  CALL @nx_ss_next
  CMP r1,r0
  JMP[EQ] @nx_fc_eof2
  CALL @nx_ss_kw
  LA r1,#NX_CMD
  LA r2,@ss_kw_esac
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_esac_after
  LA r1,#NX_CMD
  LA r2,@nx_c_while
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_l2_open
  LA r1,#NX_CMD
  LA r2,@nx_c_for
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_l2_open
  LA r1,#NX_CMD
  LA r2,@nx_c_if
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_l2_open
  LA r1,#NX_CMD
  LA r2,@nx_c_case
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_l2_open
  LA r1,#NX_CMD
  LA r2,@nx_c_fi
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_l2_close
  LA r1,#NX_CMD
  LA r2,@nx_c_done
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_fc_l2_close
  JMP @nx_fc_to_esac
nx_fc_l2_open:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  ADD r3,r3,r13
  ST r3,r12,#SG_FDEPTH
  JMP @nx_fc_to_esac
nx_fc_l2_close:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  CMP r3,r0
  JMP[EQ] @nx_fc_to_esac
  SUB r3,r3,r13
  ST r3,r12,#SG_FDEPTH
  JMP @nx_fc_to_esac
nx_fc_esac:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  CMP r3,r0
  JMP[NE] @nx_fc_close
  LD r1,r12,#SG_SEGSTART
  ST r1,r12,#SG_CASEEND
nx_fc_esac_after:
  LA r12,#NX_SG
  LD r1,r12,#SG_FSCAN
  ST r1,r12,#SG_AFTER
  JMP @nx_fc_ret
nx_fc_eof:
  LA r12,#NX_SG
  LD r1,r12,#SG_FEND
  ST r1,r12,#SG_CASEEND
  ST r1,r12,#SG_AFTER
  JMP @nx_fc_ret
nx_fc_eof2:
  LA r12,#NX_SG
  LD r1,r12,#SG_FEND
  ST r1,r12,#SG_AFTER
nx_fc_ret:
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------

; nx_ss_aux_get: r1=field (4..7) -> r1=top entry field.  Frameless.
nx_ss_aux_get:
  ADD r9,r1,r0
  LA r12,#NX_SG
  LD r3,r12,#SG_RDEPTH
  SUB r3,r3,r13
  MOVI r4,8
  MUL r5,r3,r4
  LA r6,#NX_SRNG
  ADD r5,r5,r6
  MOVI r7,4
  CMP r9,r7
  JMP[EQ] @nx_ag4
  MOVI r7,5
  CMP r9,r7
  JMP[EQ] @nx_ag5
  MOVI r7,6
  CMP r9,r7
  JMP[EQ] @nx_ag6
  LD r1,r5,7
  RET
nx_ag4:
  LD r1,r5,4
  RET
nx_ag5:
  LD r1,r5,5
  RET
nx_ag6:
  LD r1,r5,6
  RET

; nx_ss_aux_set: r1=field (4..7), r2=value.  Frameless.
nx_ss_aux_set:
  ADD r9,r1,r0
  ADD r10,r2,r0
  LA r12,#NX_SG
  LD r3,r12,#SG_RDEPTH
  SUB r3,r3,r13
  MOVI r4,8
  MUL r5,r3,r4
  LA r6,#NX_SRNG
  ADD r5,r5,r6
  MOVI r7,4
  CMP r9,r7
  JMP[EQ] @nx_as4
  MOVI r7,5
  CMP r9,r7
  JMP[EQ] @nx_as5
  MOVI r7,6
  CMP r9,r7
  JMP[EQ] @nx_as6
  ST r10,r5,7
  RET
nx_as4:
  ST r10,r5,4
  RET
nx_as5:
  ST r10,r5,5
  RET
nx_as6:
  ST r10,r5,6
  RET

nx_ss_cur_scan:
  LA r12,#NX_SG
  LD r3,r12,#SG_RDEPTH
  SUB r3,r3,r13
  MOVI r4,8
  MUL r5,r3,r4
  LA r6,#NX_SRNG
  ADD r5,r5,r6
  LD r1,r5,2
  RET
nx_ss_cur_end:
  LA r12,#NX_SG
  LD r3,r12,#SG_RDEPTH
  SUB r3,r3,r13
  MOVI r4,8
  MUL r5,r3,r4
  LA r6,#NX_SRNG
  ADD r5,r5,r6
  LD r1,r5,1
  RET
nx_ss_set_scan:
  ADD r9,r1,r0
  LA r12,#NX_SG
  LD r3,r12,#SG_RDEPTH
  SUB r3,r3,r13
  MOVI r4,8
  MUL r5,r3,r4
  LA r6,#NX_SRNG
  ADD r5,r5,r6
  ST r9,r5,2
  RET

; ---------------------------------------------------------------------------
; nx_ss_if
nx_ss_if:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r12,#NX_SG
  LD r1,r12,#SG_TOKREST
  LA r2,#NX_SCOND
  CALL @nx_copy
  CALL @nx_ss_eval_cond
  LA r12,#NX_SG
  ST r1,r12,#SG_CONDST
  CALL @nx_ss_cur_scan
  ADD r2,r1,r0
  MOVI r1,4
  CALL @nx_ss_aux_set
  CALL @nx_ss_cur_end
  LA r12,#NX_SG
  ST r1,r12,#SG_FEND
  MOVI r1,4
  CALL @nx_ss_aux_get
  LA r12,#NX_SG
  ST r1,r12,#SG_FSCAN
  CALL @nx_ss_find_ifdelim
  LA r12,#NX_SG
  LD r1,r12,#SG_DELIMEND
  ADD r2,r1,r0
  MOVI r1,5
  CALL @nx_ss_aux_set
  LA r12,#NX_SG
  LD r1,r12,#SG_FISTART
  ADD r2,r1,r0
  MOVI r1,6
  CALL @nx_ss_aux_set
  LA r12,#NX_SG
  LD r1,r12,#SG_AFTER
  ADD r2,r1,r0
  MOVI r1,7
  CALL @nx_ss_aux_set
  LA r12,#NX_SG
  LD r3,r12,#SG_CONDST
  CMP r3,r0
  JMP[EQ] @nx_ss_if_true
nx_ss_if_false:
  LA r12,#NX_SG
  LD r3,r12,#SG_DELIMKW
  MOVI r4,2
  CMP r3,r4
  JMP[EQ] @nx_ss_if_donefi
  MOVI r4,1
  CMP r3,r4
  JMP[EQ] @nx_ss_if_else
  CALL @nx_ss_deltxt_cond
  CALL @nx_ss_eval_cond
  ST r1,r14,2
  MOVI r1,5
  CALL @nx_ss_aux_get
  ST r1,r14,3
  JMP @nx_ss_if_nextdelim
; Re-scan from the end of the last elif/else segment so that a taken elif
; branch ends at the next delimiter (or fi), never inside a later branch.
nx_ss_if_nextdelim:
  MOVI r1,5
  CALL @nx_ss_aux_get
  LA r12,#NX_SG
  ST r1,r12,#SG_FSCAN
  CALL @nx_ss_find_ifdelim
  LA r12,#NX_SG
  LD r1,r12,#SG_DELIMEND
  ADD r2,r1,r0
  MOVI r1,5
  CALL @nx_ss_aux_set
  LA r12,#NX_SG
  LD r1,r12,#SG_FISTART
  ADD r2,r1,r0
  MOVI r1,6
  CALL @nx_ss_aux_set
  LA r12,#NX_SG
  LD r1,r12,#SG_AFTER
  ADD r2,r1,r0
  MOVI r1,7
  CALL @nx_ss_aux_set
  LD r1,r14,2
  CMP r1,r0
  JMP[NE] @nx_ss_if_false
  LA r12,#NX_SG
  LD r2,r12,#SG_DELIMST
  CMP r2,r0
  JMP[NE] @nx_ss_if_elx
  LD r2,r12,#SG_FISTART
nx_ss_if_elx:
  LD r1,r14,3
  CALL @nx_scr_exec
  JMP @nx_ss_if_donefi
nx_ss_if_else:
  MOVI r1,5
  CALL @nx_ss_aux_get
  ST r1,r14,1
  MOVI r1,6
  CALL @nx_ss_aux_get
  ADD r2,r1,r0
  LD r1,r14,1
  CALL @nx_scr_exec
  JMP @nx_ss_if_donefi
nx_ss_if_true:
  MOVI r1,4
  CALL @nx_ss_aux_get
  ADD r9,r1,r0
  LA r12,#NX_SG
  LD r2,r12,#SG_DELIMST
  CMP r2,r0
  JMP[NE] @nx_ss_if_true_x
  LD r2,r12,#SG_FISTART
nx_ss_if_true_x:
  ADD r1,r9,r0
  CALL @nx_scr_exec
nx_ss_if_donefi:
  MOVI r1,7
  CALL @nx_ss_aux_get
  CALL @nx_ss_set_scan
  ADDI r14,r14,-9
  LD r15,r14,0
  JMP @nx_se_loop

nx_ss_deltxt_cond:
  LA r1,#NX_SDELTXT
  MOVI r2,0
nx_dc_skip:
  ADD r3,r1,r2
  LDB r4,r3,0
  CMP r4,r0
  JMP[EQ] @nx_dc_done
  MOVI r5,32
  CMP r4,r5
  JMP[EQ] @nx_dc_rest
  MOVI r5,9
  CMP r4,r5
  JMP[EQ] @nx_dc_rest
  ADD r2,r2,r13
  JMP @nx_dc_skip
nx_dc_rest:
  ADD r3,r1,r2
  LDB r4,r3,0
  MOVI r5,32
  CMP r4,r5
  JMP[EQ] @nx_dc_r1
  MOVI r5,9
  CMP r4,r5
  JMP[EQ] @nx_dc_r1
  JMP @nx_dc_copy
nx_dc_r1:
  ADD r2,r2,r13
  JMP @nx_dc_rest
nx_dc_copy:
  LA r5,#NX_SCOND
nx_dc_cl:
  LDB r4,r3,0
  CMP r4,r0
  JMP[EQ] @nx_dc_done
  STB r4,r5,0
  ADD r3,r3,r13
  ADD r5,r5,r13
  JMP @nx_dc_cl
nx_dc_done:
  STB r0,r5,0
  RET

; ---------------------------------------------------------------------------
; nx_ss_while
nx_ss_while:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r12,#NX_SG
  LD r1,r12,#SG_TOKREST
  LA r2,#NX_SCOND
  CALL @nx_copy
  CALL @nx_ss_cur_scan
  ADD r2,r1,r0
  MOVI r1,4
  CALL @nx_ss_aux_set
  CALL @nx_ss_cur_end
  LA r12,#NX_SG
  ST r1,r12,#SG_FEND
  MOVI r1,4
  CALL @nx_ss_aux_get
  LA r12,#NX_SG
  ST r1,r12,#SG_FSCAN
  CALL @nx_ss_find_done
  LA r12,#NX_SG
  LD r1,r12,#SG_DONE
  ADD r2,r1,r0
  MOVI r1,5
  CALL @nx_ss_aux_set
  LA r12,#NX_SG
  LD r1,r12,#SG_AFTER
  ADD r2,r1,r0
  MOVI r1,6
  CALL @nx_ss_aux_set
nx_ss_wh_loop:
  CALL @nx_ss_eval_cond
  CMP r1,r0
  JMP[NE] @nx_ss_wh_exit
  MOVI r1,4
  CALL @nx_ss_aux_get
  ST r1,r14,1
  MOVI r1,5
  CALL @nx_ss_aux_get
  ADD r2,r1,r0
  LD r1,r14,1
  CALL @nx_scr_exec
  LA r12,#NX_SG
  LD r3,r12,#SG_BRK
  CMP r3,r0
  JMP[EQ] @nx_ss_wh_nobrk
  ST r0,r12,#SG_BRK
  JMP @nx_ss_wh_exit
nx_ss_wh_nobrk:
  LD r3,r12,#SG_CONT
  CMP r3,r0
  JMP[EQ] @nx_ss_wh_nocont
  ST r0,r12,#SG_CONT
  JMP @nx_ss_wh_loop
nx_ss_wh_nocont:
  LD r3,r12,#SG_QUIT
  CMP r3,r0
  JMP[NE] @nx_ss_wh_exit
  LD r3,r12,#SG_RET
  CMP r3,r0
  JMP[NE] @nx_ss_wh_exit
  JMP @nx_ss_wh_loop
nx_ss_wh_exit:
  MOVI r1,6
  CALL @nx_ss_aux_get
  CALL @nx_ss_set_scan
  ADDI r14,r14,-9
  LD r15,r14,0
  JMP @nx_se_loop

; nx_ss_for
nx_ss_for:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r12,#NX_SG
  LD r1,r12,#SG_TOKREST
  LA r2,#NX_SNAME
  CALL @nx_next_token
  LA r5,#NX_SEG0
  SUB r6,r1,r5
nx_for_words:
  LA r3,#NX_SEG0
  ADD r3,r3,r6
  LDB r4,r3,0
  MOVI r7,32
  CMP r4,r7
  JMP[EQ] @nx_for_words1
  MOVI r7,9
  CMP r4,r7
  JMP[EQ] @nx_for_words1
  JMP @nx_for_words2
nx_for_words1:
  ADD r3,r3,r13
  ADD r6,r6,r13
  LDB r4,r3,0
  MOVI r7,32
  CMP r4,r7
  JMP[EQ] @nx_for_words1
  MOVI r7,9
  CMP r4,r7
  JMP[EQ] @nx_for_words1
  JMP @nx_for_words2
nx_for_words2:
  LA r3,#NX_SEG0
  ADD r3,r3,r6
  MOVI r4,105
  LDB r5,r3,0
  CMP r5,r4
  JMP[NE] @nx_for_copywords
  ADD r3,r3,r13
  LDB r5,r3,0
  MOVI r4,110
  CMP r5,r4
  JMP[NE] @nx_for_copywords
  ADD r6,r6,r13
  ADD r6,r6,r13
nx_for_copywords:
  LA r10,#NX_SWORDS
  MOVI r11,0
nx_for_cwl:
  LA r3,#NX_SEG0
  ADD r3,r3,r6
  LDB r4,r3,0
  CMP r4,r0
  JMP[EQ] @nx_for_cwd
  MOVI r7,511
  CMP r11,r7
  JMP[GE] @nx_for_cwd
  STB r4,r10,0
  ADD r10,r10,r13
  ADD r11,r11,r13
  ADD r6,r6,r13
  JMP @nx_for_cwl
nx_for_cwd:
  STB r0,r10,0
  LA r12,#NX_SG
  LA r1,#NX_SWORDS
  ST r1,r12,#SG_FORPTR
  CALL @nx_ss_cur_scan
  ADD r2,r1,r0
  MOVI r1,4
  CALL @nx_ss_aux_set
  CALL @nx_ss_cur_end
  LA r12,#NX_SG
  ST r1,r12,#SG_FEND
  MOVI r1,4
  CALL @nx_ss_aux_get
  LA r12,#NX_SG
  ST r1,r12,#SG_FSCAN
  CALL @nx_ss_find_done
  LA r12,#NX_SG
  LD r1,r12,#SG_DONE
  ADD r2,r1,r0
  MOVI r1,5
  CALL @nx_ss_aux_set
  LA r12,#NX_SG
  LD r1,r12,#SG_AFTER
  ADD r2,r1,r0
  MOVI r1,6
  CALL @nx_ss_aux_set
  LA r1,#NX_SWORDS
  ADD r2,r1,r0
  MOVI r1,7
  CALL @nx_ss_aux_set
nx_ss_fo_loop:
  MOVI r1,7
  CALL @nx_ss_aux_get
  LA r2,#NX_A1
  CALL @nx_next_token
  ADD r2,r1,r0
  MOVI r1,7
  CALL @nx_ss_aux_set
  LA r1,#NX_A1
  LDB r2,r1,0
  CMP r2,r0
  JMP[EQ] @nx_ss_fo_exit
  LA r1,#NX_SNAME
  LA r2,#NX_A1
  CALL @nx_var_set
  MOVI r1,4
  CALL @nx_ss_aux_get
  ST r1,r14,1
  MOVI r1,5
  CALL @nx_ss_aux_get
  ADD r2,r1,r0
  LD r1,r14,1
  CALL @nx_scr_exec
  LA r12,#NX_SG
  LD r3,r12,#SG_BRK
  CMP r3,r0
  JMP[EQ] @nx_ss_fo_nobrk
  ST r0,r12,#SG_BRK
  JMP @nx_ss_fo_exit
nx_ss_fo_nobrk:
  LD r3,r12,#SG_CONT
  CMP r3,r0
  JMP[EQ] @nx_ss_fo_nocont
  ST r0,r12,#SG_CONT
  JMP @nx_ss_fo_loop
nx_ss_fo_nocont:
  LD r3,r12,#SG_QUIT
  CMP r3,r0
  JMP[NE] @nx_ss_fo_exit
  LD r3,r12,#SG_RET
  CMP r3,r0
  JMP[NE] @nx_ss_fo_exit
  JMP @nx_ss_fo_loop
nx_ss_fo_exit:
  MOVI r1,6
  CALL @nx_ss_aux_get
  CALL @nx_ss_set_scan
  ADDI r14,r14,-9
  LD r15,r14,0
  JMP @nx_se_loop

; ---------------------------------------------------------------------------
; nx_ss_case
nx_se_case:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r12,#NX_SG
  LD r1,r12,#SG_TOKREST
  LA r2,#NX_SSUBJ
  CALL @nx_next_token
  CALL @nx_ss_cur_scan
  ST r1,r14,1
  CALL @nx_ss_cur_end
  LA r12,#NX_SG
  ST r1,r12,#SG_FEND
  LD r1,r14,1
  ST r1,r12,#SG_FSCAN
  ST r0,r12,#SG_FDEPTH
nx_ss_case_l:
  CALL @nx_ss_next
  CMP r1,r0
  JMP[EQ] @nx_ss_case_none
  CALL @nx_ss_kw
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  CMP r3,r0
  JMP[EQ] @nx_ss_case_d0
  LA r1,#NX_CMD
  LA r2,@nx_c_fi
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_case_dec
  LA r1,#NX_CMD
  LA r2,@nx_c_done
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_case_dec
  LA r1,#NX_CMD
  LA r2,@ss_kw_esac
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_case_dec
  JMP @nx_ss_case_l
nx_ss_case_dec:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  SUB r3,r3,r13
  ST r3,r12,#SG_FDEPTH
  JMP @nx_ss_case_l
nx_ss_case_d0:
  LA r1,#NX_CMD
  LA r2,@nx_c_while
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_case_inc
  LA r1,#NX_CMD
  LA r2,@nx_c_for
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_case_inc
  LA r1,#NX_CMD
  LA r2,@nx_c_if
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_case_inc
  LA r1,#NX_CMD
  LA r2,@nx_c_case
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_case_inc
  LA r1,#NX_CMD
  LA r2,@ss_kw_esac
  CALL @nx_streq
  CMP r1,r0
  JMP[NE] @nx_ss_case_none
  CALL @nx_ss_pat_match
  CMP r1,r0
  JMP[EQ] @nx_ss_case_l
  LA r12,#NX_SG
  LD r1,r12,#SG_SEGSTART
  LD r2,r12,#SG_PAREN
  ADD r1,r1,r2
  ADD r2,r1,r0
  MOVI r1,4
  CALL @nx_ss_aux_set
  LA r12,#NX_SG
  LD r2,r12,#SG_FEND
  CALL @nx_ss_find_caseend
  LA r12,#NX_SG
  LD r1,r12,#SG_CASEEND
  ADD r2,r1,r0
  MOVI r1,5
  CALL @nx_ss_aux_set
  LA r12,#NX_SG
  LD r1,r12,#SG_AFTER
  ADD r2,r1,r0
  MOVI r1,6
  CALL @nx_ss_aux_set
  MOVI r1,4
  CALL @nx_ss_aux_get
  ST r1,r14,1
  MOVI r1,5
  CALL @nx_ss_aux_get
  ADD r2,r1,r0
  LD r1,r14,1
  CALL @nx_scr_exec
  MOVI r1,6
  CALL @nx_ss_aux_get
  CALL @nx_ss_set_scan
  ADDI r14,r14,-9
  LD r15,r14,0
  JMP @nx_se_loop
nx_ss_case_inc:
  LA r12,#NX_SG
  LD r3,r12,#SG_FDEPTH
  ADD r3,r3,r13
  ST r3,r12,#SG_FDEPTH
  JMP @nx_ss_case_l
nx_ss_case_none:
  LA r12,#NX_SG
  LD r1,r12,#SG_FSCAN
  CALL @nx_ss_set_scan
  ADDI r14,r14,-9
  LD r15,r14,0
  JMP @nx_se_loop

; nx_ss_pat_match: NX_SEG0 pattern before ')' vs NX_SSUBJ -> r1=1/0.
; SG_PAREN = index just after ')' in the segment.  Frameless; uses r1-r9.
nx_ss_pat_match:
  LA r1,#NX_SEG0
  MOVI r2,0
nx_pm_find:
  ADD r3,r1,r2
  LDB r4,r3,0
  CMP r4,r0
  JMP[EQ] @nx_pm_no
  MOVI r5,41
  CMP r4,r5
  JMP[EQ] @nx_pm_found
  ADD r2,r2,r13
  JMP @nx_pm_find
nx_pm_found:
  LA r12,#NX_SG
  ADD r5,r2,r13
  ST r5,r12,#SG_PAREN
  MOVI r3,0
nx_pm_alt:
nx_pm_askip:
  CMP r3,r2
  JMP[GE] @nx_pm_no
  ADD r4,r1,r3
  LDB r5,r4,0
  MOVI r6,32
  CMP r5,r6
  JMP[EQ] @nx_pm_askip1
  MOVI r6,9
  CMP r5,r6
  JMP[EQ] @nx_pm_askip1
  JMP @nx_pm_cmp2
nx_pm_askip1:
  ADD r3,r3,r13
  JMP @nx_pm_askip
nx_pm_cmp2:
  LA r7,#NX_SSUBJ
  MOVI r6,0
nx_pm_cl:
  ADD r8,r3,r6
  ADD r9,r1,r8
  LDB r5,r9,0
  MOVI r8,42
  CMP r5,r8
  JMP[EQ] @nx_pm_yes
  MOVI r8,124
  CMP r5,r8
  JMP[EQ] @nx_pm_nextalt
  MOVI r8,41
  CMP r5,r8
  JMP[EQ] @nx_pm_chk_subj_end
  ADD r8,r7,r6
  LDB r8,r8,0
  CMP r5,r8
  JMP[EQ] @nx_pm_same
  MOVI r9,32
  CMP r5,r9
  JMP[EQ] @nx_pm_spacechk
  MOVI r9,9
  CMP r5,r9
  JMP[EQ] @nx_pm_spacechk
  JMP @nx_pm_nextalt
nx_pm_spacechk:
  CMP r8,r0
  JMP[EQ] @nx_pm_yes
  JMP @nx_pm_nextalt
nx_pm_same:
  CMP r5,r0
  JMP[EQ] @nx_pm_yes
  ADD r6,r6,r13
  JMP @nx_pm_cl
nx_pm_chk_subj_end:
  ADD r8,r7,r6
  LDB r5,r8,0
  CMP r5,r0
  JMP[EQ] @nx_pm_yes
  JMP @nx_pm_nextalt
nx_pm_nextalt:
nx_pm_na_l:
  CMP r3,r2
  JMP[GE] @nx_pm_no
  ADD r4,r1,r3
  LDB r5,r4,0
  MOVI r6,124
  CMP r5,r6
  JMP[EQ] @nx_pm_na_found
  ADD r3,r3,r13
  JMP @nx_pm_na_l
nx_pm_na_found:
  ADD r3,r3,r13
  JMP @nx_pm_alt
nx_pm_yes:
  MOVI r1,1
  RET
nx_pm_no:
  MOVI r1,0
  RET

; ---------------------------------------------------------------------------
; flow small handlers (frameless tails into the exec loop)
nx_ss_return:
  LA r12,#NX_SG
  LD r1,r12,#SG_TOKREST
  LDB r2,r1,0
  CMP r2,r0
  JMP[EQ] @nx_sr_zero
  CALL @nx_atoi
  JMP @nx_sr_store
nx_sr_zero:
  MOVI r1,0
nx_sr_store:
  LA r12,#NX_SG
  ST r1,r12,#SG_STATUS
  MOVI r1,1
  ST r1,r12,#SG_RET
  JMP @nx_se_loop

nx_ss_break:
  LA r12,#NX_SG
  MOVI r1,1
  ST r1,r12,#SG_BRK
  JMP @nx_se_loop

nx_ss_continue:
  LA r12,#NX_SG
  MOVI r1,1
  ST r1,r12,#SG_CONT
  JMP @nx_se_loop

nx_ss_exitk:
  LA r12,#NX_SG
  LD r1,r12,#SG_TOKREST
  LDB r2,r1,0
  CMP r2,r0
  JMP[EQ] @nx_sk_zero
  CALL @nx_atoi
  JMP @nx_sk_store
nx_sk_zero:
  MOVI r1,0
nx_sk_store:
  LA r12,#NX_SG
  ST r1,r12,#SG_STATUS
  MOVI r1,1
  ST r1,r12,#SG_QUIT
  JMP @nx_se_loop

nx_ss_is_def:
  LA r1,#NX_CMD
  MOVI r2,0
nx_sd_l:
  ADD r3,r1,r2
  LDB r4,r3,0
  CMP r4,r0
  JMP[EQ] @nx_sd_no
  MOVI r5,40
  CMP r4,r5
  JMP[EQ] @nx_sd_y
  ADD r2,r2,r13
  JMP @nx_sd_l
nx_sd_no:
  MOVI r1,0
  RET
nx_sd_y:
  MOVI r1,1
  RET

; nx_ss_funcdef: register function from current segment; advance scan.
nx_ss_funcdef:
  ST r15,r14,0
  ADDI r14,r14,9
  LA r1,#NX_CMD
  LA r2,#NX_SNAME
  MOVI r3,0
nx_fd_nl:
  LDB r4,r1,0
  CMP r4,r0
  JMP[EQ] @nx_fd_nd
  MOVI r5,40
  CMP r4,r5
  JMP[EQ] @nx_fd_nd
  STB r4,r2,0
  ADD r1,r1,r13
  ADD r2,r2,r13
  ADD r3,r3,r13
  MOVI r5,31
  CMP r3,r5
  JMP[LT] @nx_fd_nl
nx_fd_nd:
  STB r0,r2,0
  LA r1,#NX_SEG0
  MOVI r2,0
nx_fd_bl:
  ADD r3,r1,r2
  LDB r4,r3,0
  CMP r4,r0
  JMP[EQ] @nx_fd_nobrace
  MOVI r5,123
  CMP r4,r5
  JMP[EQ] @nx_fd_bfound
  ADD r2,r2,r13
  JMP @nx_fd_bl
nx_fd_nobrace:
  JMP @nx_fd_loop
nx_fd_bfound:
  LA r12,#NX_SG
  LD r1,r12,#SG_SEGSTART
  ADD r1,r1,r2
  ADD r1,r1,r13
  ST r1,r14,1
  ST r1,r14,4
  CALL @nx_ss_cur_end
  ST r1,r14,2
  LD r10,r14,1
  MOVI r3,1
nx_fb_l:
  LD r10,r14,1
  LD r4,r14,2
  CMP r10,r4
  JMP[GE] @nx_fb_eof
  LA r12,#NX_SG
  LD r5,r12,#SG_BUF
  ADD r5,r5,r10
  LDB r6,r5,0
  MOVI r7,123
  CMP r6,r7
  JMP[EQ] @nx_fb_open
  MOVI r7,125
  CMP r6,r7
  JMP[EQ] @nx_fb_close
  ADD r10,r10,r13
  ST r10,r14,1
  JMP @nx_fb_l
nx_fb_open:
  ADD r3,r3,r13
  ADD r10,r10,r13
  ST r10,r14,1
  JMP @nx_fb_l
nx_fb_close:
  SUB r3,r3,r13
  CMP r3,r0
  JMP[EQ] @nx_fb_found
  ADD r10,r10,r13
  ST r10,r14,1
  JMP @nx_fb_l
nx_fb_found:
  ST r10,r14,3
  MOVI r4,0
nx_fn_slot:
  ST r4,r14,5
  MOVI r5,8
  CMP r4,r5
  JMP[GE] @nx_fd_loop
  MOVI r5,4
  MUL r6,r4,r5
  LA r7,#NX_SFN
  ADD r6,r6,r7
  LD r8,r6,3
  CMP r8,r0
  JMP[EQ] @nx_fn_use
  LD r1,r6,0
  LA r2,#NX_SNAME
  CALL @nx_script_streqb
  LD r4,r14,5
  CMP r1,r0
  JMP[NE] @nx_fn_use
  ADD r4,r4,r13
  JMP @nx_fn_slot
nx_fn_use:
  LD r4,r14,5
  MOVI r5,32
  MUL r6,r4,r5
  LA r7,#NX_SFNAMES
  ADD r2,r6,r7
  LA r1,#NX_SNAME
  MOVI r3,31
  CALL @nx_copy_max
  LD r4,r14,5
  MOVI r5,4
  MUL r6,r4,r5
  LA r7,#NX_SFN
  ADD r6,r6,r7
  LD r1,r14,4
  ST r1,r6,1
  MOVI r1,1
  ST r1,r6,3
  LD r1,r14,3
  ST r1,r6,2
  LA r2,#NX_SFNAMES
  MOVI r5,32
  MUL r8,r4,r5
  ADD r2,r2,r8
  ST r2,r6,0
  LD r1,r14,3
  ADD r1,r1,r13
  CALL @nx_ss_set_scan
  JMP @nx_fd_loop
nx_fb_eof:
nx_fd_loop:
  ADDI r14,r14,-9
  LD r15,r14,0
  JMP @nx_se_loop

; nx_ss_find_fn: r1=NX_CMD byte -> r1=entry word ptr or 0.
nx_ss_find_fn:
  ST r15,r14,0
  ADDI r14,r14,9
  ST r1,r14,1
  MOVI r4,0
  ST r4,r14,2
nx_ff_l:
  LD r4,r14,2
  MOVI r5,8
  CMP r4,r5
  JMP[GE] @nx_ff_no
  MOVI r5,4
  MUL r6,r4,r5
  LA r7,#NX_SFN
  ADD r6,r6,r7
  LD r8,r6,3
  CMP r8,r0
  JMP[EQ] @nx_ff_next
  LD r1,r6,0
  LD r2,r14,1
  CALL @nx_script_streqb
  LD r4,r14,2
  CMP r1,r0
  JMP[NE] @nx_ff_yes
nx_ff_next:
  ADD r4,r4,r13
  ST r4,r14,2
  JMP @nx_ff_l
nx_ff_yes:
  MOVI r5,4
  MUL r8,r4,r5
  LA r7,#NX_SFN
  ADD r1,r7,r8
  JMP @nx_ff_d
nx_ff_no:
  MOVI r1,0
nx_ff_d:
  ADDI r14,r14,-9
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
ss_kw_elif:
.str "elif"
ss_kw_return:
.str "return"
ss_kw_break:
.str "break"
ss_kw_continue:
.str "continue"
ss_kw_esac:
.str "esac"
ss_kw_caseend:
.str ";;"
nx_c_if:
.str "if"
nx_c_then:
.str "then"
nx_c_while:
.str "while"
nx_c_do:
.str "do"
nx_c_for:
.str "for"
nx_c_case:
.str "case"
nx_c_else:
.str "else"
nx_c_fi:
.str "fi"
nx_c_done:
.str "done"

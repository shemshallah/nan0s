; nfd_dup_test.nas - nfd_open/write/dup2/close/read persistence test.
; The write goes through a duplicated fd 1, close flushes, reopen reads it.
; Prints "<bytes> hello" then P on success.
.org 0
JMP @main
.org 0x1000
.equ W_HEAP     0xF03D6
.equ C_HEAP     8100000
.equ W_RAND     0xF059B
.equ W_TA       0xF0605
.equ W_TB       0xF0606
.equ W_TC       0xF0607
.equ W_TM0      0xF05FC
.equ W_TM1      0xF05FD
.equ W_TM2      0xF05FE
.equ W_TM3      0xF05FF
.equ W_TM4      0xF0600
.equ W_TM7      0xF0603
.equ W_TM8      0xF0604
.equ W_TD       0xF0608
.equ W_TE       0xF0609
.equ W_STDPB    0xF071C
.equ W_SNOUT    0xF059C
.equ W_SNTMP1   0xF059F
.equ W_SNTMP2   0xF05A0
.equ W_SNTMP3   0xF05A1
.equ W_SNLIM    0xF059D
.equ W_SNPOS    0xF059E
.equ R_T1       0xF01FA
.equ W_PF_ARGC  0xF03DC
.equ W_PF_OFF   0xF03DD
.equ W_PF_IDX   0xF03DB
.equ W_HEAP_END   0xF0737
.equ W_HEAP_LIMIT 0xF0730
.equ W_HEAP_INIT 0xF0719
.equ NPIPE_MAX  8
.equ FNB    10640000
.equ INB    10641000
.equ T_FD 0x100
.equ T_N 0x101
.equ T_HEAP 0x110
.include "../../src/lib/nfs2.nas"
.include "../../src/lib/bare.nas"
.include "../../src/lib/stdio.nas"
.include "../../src/lib/nixfd.nas"
.include "../../src/lib/nixfd_last.nas"

main:
  MOVI r13,1
  LA r14,0x100000
  CALL @nfd_init
  LA r1,@path
  MOVI r2,1
  CALL @nfd_open
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[EQ] @fail
  ST r1,r0,#T_FD
  MOVI r2,1
  CALL @nfd_dup2
  CMP r1,r0
  JMP[NE] @fail
  LD r1,r0,#T_FD
  CALL @nfd_close
  MOVI r1,1
  LA r2,@msg
  SHL r2,r2,2
  MOVI r1,1
  MOVI r3,5
  CALL @nfd_write
  MOVI r3,5
  CMP r1,r3
  JMP[NE] @fail
  MOVI r1,1
  CALL @nfd_close
  LA r1,@path
  MOVI r2,0
  CALL @nfd_open
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[EQ] @fail
  ADD r4,r1,r0
  ADD r1,r4,r0
  LA r2,@buf
  SHL r2,r2,2
  MOVI r3,8
  CALL @nfd_read
  ST r1,r0,#T_N
  ADD r1,r4,r0
  CALL @nfd_close
  LD r5,r0,#T_N
  MOVI r1,48
  ADD r1,r1,r5
  PUTC r1
  MOVI r1,32
  PUTC r1
  LA r6,@buf
  SHL r6,r6,2
  MOVI r7,5
ndump:
  LDB r1,r6,0
  PUTC r1
  ADDI r6,r6,1
  SUB r7,r7,r13
  CMP r7,r0
  JMP[NE] @ndump
  MOVI r1,10
  PUTC r1
  MOVI r1,80
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

; ---- minimal heap/string helpers (real ncc versions are in ncc.nas) ----
ni_strlen:
  MOVI r2,0
nsl_l:
  LDB r3,r1,0
  CMP r3,r0
  JMP[EQ] @nsl_d
  ADDI r1,r1,1
  ADD r2,r2,r13
  JMP @nsl_l
nsl_d:
  ADD r1,r2,r0
  RET

ni_memcpy_raw:
nmm_l:
  CMP r3,r0
  JMP[EQ] @nmm_d
  LDB r4,r2,0
  STB r4,r1,0
  ADDI r1,r1,1
  ADDI r2,r2,1
  SUB r3,r3,r13
  JMP @nmm_l
nmm_d:
  RET

ni_malloc:
  LD r2,r0,#T_HEAP
  CMP r2,r0
  JMP[NE] @nim_h
  LA r2,0x800000
  ST r2,r0,#T_HEAP
nim_h:
  ADDI r3,r2,3
  SHR r3,r3,2
  SHL r3,r3,2
  ADD r4,r3,r1
  ST r4,r0,#T_HEAP
  ADD r1,r3,r0
  RET

ni_realloc:
  JMP @ni_malloc

; ---- test stubs (no terminal/pipe/ATA path in this guest) ----
ncc_putc_base:
  RET
np_read:
  LA r1,0xFFFFFFFF
  RET
np_write:
  LA r1,0xFFFFFFFF
  RET
np_open:
  LA r1,0xFFFFFFFF
  RET
np_close:
  LA r1,0xFFFFFFFF
  RET
vc_line_lock:
  RET
vc_line_unlock:
  RET
vc_putc:
  RET
ni_pop:
  MOVI r1,0
  RET
ni_push:
  MOVI r1,0
  RET
ni_pop_size:
  MOVI r1,0
  RET
ni_arg:
  MOVI r1,0
  RET
ni_printf:
  RET
nbi_d:
  RET
nbi_zero:
  RET
ata_present:
  MOVI r1,0
  RET
ata_read28:
  LA r1,0xFFFFFFFF
  RET
ata_write28:
  LA r1,0xFFFFFFFF
  RET
g_stdin_ready:
  .word 0
g_stdin_eof:
  .word 0
g_stdin_want:
  .word 0
g_stdin_len:
  .word 0
g_stdin_pos:
  .word 0
g_vc_lock:
  .word 0
g_vc_hold:
  .word 0
tk_id:
  .word 0
ncc_fd:
  .word 0

path:
  .str "/t.nas"
msg:
  .str "hello"
buf:
  .word 0,0,0

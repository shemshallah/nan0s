; nawk.nas - NaN-native pattern/action engine.
;
; A program is an array of NaN16 payload words:
;   [ op:6 | arg1:8 | arg2:8 | flags:10 ]
;
; Records are [nf, field1, field2, ...]; nf=0 ends the stream.
; Associative tables are payload-keyed (key,value) pairs.  The scan/match
; path is the certified literal-scan shape: hit -> action, miss -> next
; record; EOF -> AWK_END/AWK_PRINT.
;
; API: nawk_run r1=program r2=program length r3=record stream
;               r4=literal table -> 0/-1
; Literal table entries: .word <payload array>, <length>.

.equ NAWK_REGS   0x6000
.equ NAWK_MAP    0x6020
.equ NAWK_DBUF   0x6060
.equ NAWK_STATE  0x6080

.equ NAWK_PROG   0x6080
.equ NAWK_PLEN   0x6081
.equ NAWK_PC     0x6082
.equ NAWK_RECS   0x6083
.equ NAWK_RPTR   0x6084
.equ NAWK_CUREC  0x6085
.equ NAWK_CURNF  0x6086
.equ NAWK_MAPN   0x6087
.equ NAWK_LITS   0x6088
.equ NAWK_OP     0x6089
.equ NAWK_A1     0x608A
.equ NAWK_A2     0x608B
.equ NAWK_FL     0x608C
.equ NAWK_I      0x608D
.equ NAWK_J      0x608E

.equ AWK_BEGIN   1
.equ AWK_SCAN    2
.equ AWK_MATCH   3
.equ AWK_FIELD   4
.equ AWK_GET     5
.equ AWK_SET     6
.equ AWK_ADD     7
.equ AWK_CONST   8
.equ AWK_PRINT   9
.equ AWK_END     10
.equ AWK_JMP     11
.equ AWK_HALT    12

nawk_run:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NAWK_PROG
  ST r2,r0,#NAWK_PLEN
  ST r3,r0,#NAWK_RECS
  ST r3,r0,#NAWK_RPTR
  ST r4,r0,#NAWK_LITS
  ST r0,r0,#NAWK_PC
  ST r0,r0,#NAWK_MAPN
  ; zero registers and map
  LA r1,#NAWK_REGS
  MOVI r2,16
nw_zr:
  CMP r2,r0
  JMP[EQ] @nw_zrd
  ST r0,r1,0
  ADD r1,r1,r13
  SUB r2,r2,r13
  JMP @nw_zr
nw_zrd:
  LA r1,#NAWK_MAP
  MOVI r2,32
nw_zm:
  CMP r2,r0
  JMP[EQ] @nw_zmd
  ST r0,r1,0
  ADD r1,r1,r13
  SUB r2,r2,r13
  JMP @nw_zm
nw_zmd:
nawk_loop:
  LD r1,r0,#NAWK_PC
  LD r2,r0,#NAWK_PLEN
  CMP r1,r2
  JMP[GE] @nawk_fail
  LD r2,r0,#NAWK_PROG
  ADD r2,r2,r1
  LD r4,r2,0
  ; decode op / arg1 / arg2 / flags
  SHR r5,r4,26
  ST r5,r0,#NAWK_OP
  SHR r5,r4,18
  MOVI r6,0xFF
  BOOL.8 r5,r5,r6
  ST r5,r0,#NAWK_A1
  SHR r5,r4,10
  MOVI r6,0xFF
  BOOL.8 r5,r5,r6
  ST r5,r0,#NAWK_A2
  MOVI r6,0x3FF
  BOOL.8 r5,r4,r6
  ST r5,r0,#NAWK_FL
  LD r1,r0,#NAWK_OP
  MOVI r2,#AWK_BEGIN
  CMP r1,r2
  JMP[EQ] @nawk_next
  MOVI r2,#AWK_SCAN
  CMP r1,r2
  JMP[EQ] @awk_scan
  MOVI r2,#AWK_MATCH
  CMP r1,r2
  JMP[EQ] @awk_match
  MOVI r2,#AWK_FIELD
  CMP r1,r2
  JMP[EQ] @awk_field
  MOVI r2,#AWK_GET
  CMP r1,r2
  JMP[EQ] @awk_get
  MOVI r2,#AWK_SET
  CMP r1,r2
  JMP[EQ] @awk_set
  MOVI r2,#AWK_ADD
  CMP r1,r2
  JMP[EQ] @awk_add
  MOVI r2,#AWK_CONST
  CMP r1,r2
  JMP[EQ] @awk_const
  MOVI r2,#AWK_PRINT
  CMP r1,r2
  JMP[EQ] @awk_print
  MOVI r2,#AWK_END
  CMP r1,r2
  JMP[EQ] @nawk_next
  MOVI r2,#AWK_JMP
  CMP r1,r2
  JMP[EQ] @awk_jmp
  MOVI r2,#AWK_HALT
  CMP r1,r2
  JMP[EQ] @nawk_ok
  JMP @nawk_fail

nawk_next:
  LD r1,r0,#NAWK_PC
  ADD r1,r1,r13
  ST r1,r0,#NAWK_PC
  JMP @nawk_loop

awk_scan:
  LD r1,r0,#NAWK_RPTR
  LD r2,r1,0
  CMP r2,r0
  JMP[EQ] @awk_scan_eof
  ST r2,r0,#NAWK_CURNF
  ADD r3,r1,r13
  ST r3,r0,#NAWK_CUREC
  ADD r4,r2,r13
  ADD r1,r1,r4
  ST r1,r0,#NAWK_RPTR
  LD r1,r0,#NAWK_A1
  ADD r2,r3,r0
  CALL @nawk_set
  JMP @nawk_next
awk_scan_eof:
  LD r1,r0,#NAWK_A2
  ST r1,r0,#NAWK_PC
  JMP @nawk_loop

awk_match:
  LD r1,r0,#NAWK_FL
  CMP r1,r0
  JMP[EQ] @awk_match_hit
  ; literal index -> (ptr,len)
  LD r1,r0,#NAWK_A1
  LD r2,r0,#NAWK_LITS
  SHL r1,r1,1
  ADD r2,r2,r1
  LD r3,r2,0
  LD r4,r2,1
  LD r5,r0,#NAWK_CUREC
  LD r6,r0,#NAWK_CURNF
  CMP r4,r6
  JMP[GT] @awk_match_miss
  SUB r6,r6,r4
  ST r0,r0,#NAWK_I
awk_mi:
  LD r1,r0,#NAWK_I
  CMP r1,r6
  JMP[GT] @awk_match_miss
  ST r0,r0,#NAWK_J
awk_mj:
  LD r2,r0,#NAWK_J
  CMP r2,r4
  JMP[GE] @awk_match_hit
  ADD r7,r5,r1
  ADD r7,r7,r2
  LD r7,r7,0
  ADD r8,r3,r2
  LD r8,r8,0
  CMP r7,r8
  JMP[NE] @awk_next_start
  ADD r2,r2,r13
  ST r2,r0,#NAWK_J
  JMP @awk_mj
awk_next_start:
  LD r1,r0,#NAWK_I
  ADD r1,r1,r13
  ST r1,r0,#NAWK_I
  JMP @awk_mi
awk_match_hit:
  LD r1,r0,#NAWK_A2
  ST r1,r0,#NAWK_PC
  JMP @nawk_loop
awk_match_miss:
  JMP @nawk_next

awk_field:
  LD r1,r0,#NAWK_A2
  CALL @nawk_get
  LD r2,r0,#NAWK_FL
  SUB r2,r2,r13
  ADD r1,r1,r2
  LD r2,r1,0
  LD r1,r0,#NAWK_A1
  CALL @nawk_set
  JMP @nawk_next

awk_add:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  ADD r4,r1,r0
  LD r1,r0,#NAWK_A2
  CALL @nawk_get
  ADD r4,r4,r1
  LD r1,r0,#NAWK_A1
  ADD r2,r4,r0
  CALL @nawk_set
  JMP @nawk_next

awk_const:
  LD r1,r0,#NAWK_A1
  LD r2,r0,#NAWK_FL
  CALL @nawk_set
  JMP @nawk_next

awk_print:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  CALL @nawk_putdec
  MOVI r1,10
  PUTC r1
  JMP @nawk_next

awk_jmp:
  LD r1,r0,#NAWK_A1
  ST r1,r0,#NAWK_PC
  JMP @nawk_loop

awk_get:
  LD r1,r0,#NAWK_A2
  CALL @nawk_get
  ADD r4,r1,r0
  LA r5,#NAWK_MAP
  LD r6,r0,#NAWK_MAPN
  MOVI r7,0
awk_get_l:
  CMP r7,r6
  JMP[GE] @awk_get_miss
  SHL r8,r7,1
  ADD r8,r5,r8
  LD r8,r8,0
  CMP r8,r4
  JMP[EQ] @awk_get_hit
  ADD r7,r7,r13
  JMP @awk_get_l
awk_get_hit:
  SHL r8,r7,1
  ADD r8,r5,r8
  LD r8,r8,1
  JMP @awk_get_store
awk_get_miss:
  MOVI r8,0
awk_get_store:
  LD r1,r0,#NAWK_A1
  ADD r2,r8,r0
  CALL @nawk_set
  JMP @nawk_next

awk_set:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  ADD r4,r1,r0
  LD r1,r0,#NAWK_A2
  CALL @nawk_get
  ADD r5,r1,r0
  LA r6,#NAWK_MAP
  LD r7,r0,#NAWK_MAPN
  MOVI r8,0
awk_set_l:
  CMP r8,r7
  JMP[GE] @awk_set_new
  SHL r9,r8,1
  ADD r9,r6,r9
  LD r9,r9,0
  CMP r9,r4
  JMP[EQ] @awk_set_upd
  ADD r8,r8,r13
  JMP @awk_set_l
awk_set_upd:
  SHL r9,r8,1
  ADD r9,r6,r9
  ST r5,r9,1
  JMP @nawk_next
awk_set_new:
  MOVI r9,16
  CMP r7,r9
  JMP[GE] @nawk_fail
  SHL r9,r7,1
  ADD r9,r6,r9
  ST r4,r9,0
  ST r5,r9,1
  ADD r7,r7,r13
  ST r7,r0,#NAWK_MAPN
  JMP @nawk_next

; nawk_get r1=index -> r1=value
nawk_get:
  LA r2,#NAWK_REGS
  ADD r2,r2,r1
  LD r1,r2,0
  RET

; nawk_set r1=index r2=value
nawk_set:
  LA r3,#NAWK_REGS
  ADD r3,r3,r1
  ST r2,r3,0
  RET

; nawk_putdec r1=value -> serial decimal
nawk_putdec:
  ST r15,r14,0
  ADD r14,r14,r13
  CMP r1,r0
  JMP[NE] @pd_nz
  MOVI r2,48
  PUTC r2
  JMP @pd_out
pd_nz:
  MOVI r3,0
pd_l:
  CMP r1,r0
  JMP[EQ] @pd_rev
  MOVI r4,10
  MODU r5,r1,r4
  DIVU r1,r1,r4
  ADDI r5,r5,48
  LA r6,#NAWK_DBUF
  ADD r6,r6,r3
  ST r5,r6,0
  ADD r3,r3,r13
  JMP @pd_l
pd_rev:
  CMP r3,r0
  JMP[EQ] @pd_out
  SUB r3,r3,r13
  LA r6,#NAWK_DBUF
  ADD r6,r6,r3
  LD r1,r6,0
  PUTC r1
  JMP @pd_rev
pd_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

nawk_ok:
  MOVI r1,0
  JMP @nawk_out
nawk_fail:
  LA r1,0xFFFFFFFF
nawk_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

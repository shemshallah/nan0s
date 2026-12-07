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
;               r4=literal table r5=regex table r6=class table
;               r7=byte output buffer r8=argument payloads -> 0/-1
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

; regex state
.equ NAWK_RXPROG 0x608F
.equ NAWK_RXLEN  0x6090
.equ NAWK_RXTAB  0x6091
.equ NAWK_CLSTAB 0x6092
.equ NAWK_SETN   0x6093
.equ NAWK_WLN    0x6094
.equ NAWK_WLH    0x6095
.equ NAWK_MATCH  0x6096
.equ NAWK_POS    0x6097
.equ NAWK_AN     0x6098
.equ NAWK_RXSN   0x6099
.equ NAWK_RXPOS  0x609A
.equ NAWK_HIT    0x609B
.equ NAWK_SETA   0x60A0
.equ NAWK_SETB   0x60C0
.equ NAWK_SEEN   0x60E0
.equ NAWK_SAVE   0x6100
.equ NAWK_WL     0x6120
.equ NAWK_EREC   0x6130
.equ NAWK_EDST   0x6131
.equ NAWK_ENF    0x6132
.equ NAWK_EVAL   0x6133
.equ NAWK_EIN    0x6134
.equ NAWK_ECNT   0x6135
.equ NAWK_OUTP   0x6136
.equ NAWK_ARGS   0x6137
.equ NAWK_BSW    0x6138
.equ NAWK_BLKP   0x6139
.equ NAWK_BLKN   0x613A
.equ NAWK_LREC   0x613B
.equ NAWK_LDST   0x613C
.equ NAWK_LN     0x613D
.equ NAWK_LCNT   0x613E

.equ REG_CHAR    0x30
.equ REG_ANY     0x31
.equ REG_CLASS   0x32
.equ REG_SPLIT   0x33
.equ REG_JMP     0x34
.equ REG_SAVE    0x35
.equ REG_MATCH   0x36
.equ REG_START   0x37
.equ REG_END     0x38
.equ REG_GREEDY  0x39
.equ AWK_RMATCH  13
.equ AWK_PRINTCAP 14
.equ AWK_EMIT32  15
.equ AWK_ARG     16
.equ AWK_EMIT8   17
.equ AWK_BSWAP   18
.equ AWK_EMIT32BE 19
.equ AWK_MUL     20
.equ AWK_DIV     21
.equ AWK_MOD     22
.equ AWK_JLT     23
.equ AWK_JGT     24
.equ AWK_JEQ     25
.equ AWK_MOV     26
.equ AWK_EMITBLK 27
.equ AWK_PEEK   28
.equ AWK_POKE   29
.equ AWK_EMITZ  30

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
  ST r5,r0,#NAWK_RXTAB
  ST r6,r0,#NAWK_CLSTAB
  ST r7,r0,#NAWK_OUTP
  ST r8,r0,#NAWK_ARGS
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
  MOVI r2,#AWK_RMATCH
  CMP r1,r2
  JMP[EQ] @awk_rmatch
  MOVI r2,#AWK_PRINTCAP
  CMP r1,r2
  JMP[EQ] @awk_printcap
  MOVI r2,#AWK_EMIT32
  CMP r1,r2
  JMP[EQ] @awk_emit32
  MOVI r2,#AWK_ARG
  CMP r1,r2
  JMP[EQ] @awk_arg
  MOVI r2,#AWK_EMIT8
  CMP r1,r2
  JMP[EQ] @awk_emit8
  MOVI r2,#AWK_BSWAP
  CMP r1,r2
  JMP[EQ] @awk_bswap
  MOVI r2,#AWK_EMIT32BE
  CMP r1,r2
  JMP[EQ] @awk_emit32be
  MOVI r2,#AWK_MUL
  CMP r1,r2
  JMP[EQ] @awk_mul
  MOVI r2,#AWK_DIV
  CMP r1,r2
  JMP[EQ] @awk_div
  MOVI r2,#AWK_MOD
  CMP r1,r2
  JMP[EQ] @awk_mod
  MOVI r2,#AWK_JLT
  CMP r1,r2
  JMP[EQ] @awk_jlt
  MOVI r2,#AWK_JGT
  CMP r1,r2
  JMP[EQ] @awk_jgt
  MOVI r2,#AWK_JEQ
  CMP r1,r2
  JMP[EQ] @awk_jeq
  MOVI r2,#AWK_MOV
  CMP r1,r2
  JMP[EQ] @awk_mov
  MOVI r2,#AWK_EMITBLK
  CMP r1,r2
  JMP[EQ] @awk_emitblk
  MOVI r2,#AWK_PEEK
  CMP r1,r2
  JMP[EQ] @awk_peek
  MOVI r2,#AWK_POKE
  CMP r1,r2
  JMP[EQ] @awk_poke
  MOVI r2,#AWK_EMITZ
  CMP r1,r2
  JMP[EQ] @awk_emitz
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

; AWK_PRINTCAP arg1=capture index -> print the payload slice [save[2n],save[2n+1])
awk_printcap:
  LD r1,r0,#NAWK_A1
  SHL r1,r1,1
  LA r2,#NAWK_SAVE
  ADD r2,r2,r1
  LD r3,r2,0
  LD r4,r2,1
  LD r5,r0,#NAWK_CUREC
  ADD r5,r5,r3
  SUB r4,r4,r3
pc_l:
  CMP r4,r0
  JMP[LE] @pc_done
  LD r1,r5,0
  PUTC r1
  ADD r5,r5,r13
  SUB r4,r4,r13
  JMP @pc_l
pc_done:
  MOVI r1,10
  PUTC r1
  JMP @nawk_next

; AWK_EMIT32 arg1=value reg -> four little-endian bytes at the output buffer
awk_emit32:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  ADD r2,r1,r0
  LD r3,r0,#NAWK_OUTP
  MOVI r4,0
em_l:
  MOVI r5,4
  CMP r4,r5
  JMP[GE] @em_done
  STB r2,r3,0
  SHR r2,r2,8
  ADD r3,r3,r13
  ADD r4,r4,r13
  JMP @em_l
em_done:
  ST r3,r0,#NAWK_OUTP
  JMP @nawk_next

; AWK_ARG arg1=dest reg flags=argument index
awk_arg:
  LD r1,r0,#NAWK_A1
  LD r2,r0,#NAWK_ARGS
  LD r3,r0,#NAWK_FL
  ADD r2,r2,r3
  LD r2,r2,0
  CALL @nawk_set
  JMP @nawk_next

; AWK_EMIT8 arg1=value reg -> one byte at the output buffer
awk_emit8:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  LD r3,r0,#NAWK_OUTP
  STB r1,r3,0
  ADD r3,r3,r13
  ST r3,r0,#NAWK_OUTP
  JMP @nawk_next

; AWK_BSWAP arg1=dest arg2=src -> swap the payload's byte order using the
; NaN word's far face (BSWAPM reverses the whole word; LD reads the payload).
awk_bswap:
  LD r1,r0,#NAWK_A1
  LD r2,r0,#NAWK_A2
  LA r3,#NAWK_REGS
  ADD r3,r3,r2
  LD r2,r3,0
  ST r2,r0,#NAWK_BSW
  LA r3,#NAWK_BSW
  BSWAPM r3,0
  LD r2,r3,0
  LD r1,r0,#NAWK_A1
  CALL @nawk_set
  JMP @nawk_next

; AWK_EMIT32BE arg1=value -> four big-endian bytes
awk_emit32be:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  ST r1,r0,#NAWK_BSW
  LA r3,#NAWK_BSW
  BSWAPM r3,0
  LD r2,r3,0
  LD r3,r0,#NAWK_OUTP
  MOVI r4,0
embe_l:
  MOVI r5,4
  CMP r4,r5
  JMP[GE] @embe_done
  STB r2,r3,0
  SHR r2,r2,8
  ADD r3,r3,r13
  ADD r4,r4,r13
  JMP @embe_l
embe_done:
  ST r3,r0,#NAWK_OUTP
  JMP @nawk_next

awk_mul:
  LD r1,r0,#NAWK_A1
  LD r2,r0,#NAWK_A2
  LA r3,#NAWK_REGS
  ADD r3,r3,r2
  LD r2,r3,0
  LD r3,r0,#NAWK_FL
  LA r4,#NAWK_REGS
  ADD r4,r4,r3
  LD r3,r4,0
  MUL r2,r2,r3
  LD r1,r0,#NAWK_A1
  CALL @nawk_set
  JMP @nawk_next

awk_div:
  LD r1,r0,#NAWK_A1
  LD r2,r0,#NAWK_A2
  LA r3,#NAWK_REGS
  ADD r3,r3,r2
  LD r2,r3,0
  LD r3,r0,#NAWK_FL
  LA r4,#NAWK_REGS
  ADD r4,r4,r3
  LD r3,r4,0
  DIVU r2,r2,r3
  LD r1,r0,#NAWK_A1
  CALL @nawk_set
  JMP @nawk_next

awk_mod:
  LD r1,r0,#NAWK_A1
  LD r2,r0,#NAWK_A2
  LA r3,#NAWK_REGS
  ADD r3,r3,r2
  LD r2,r3,0
  LD r3,r0,#NAWK_FL
  LA r4,#NAWK_REGS
  ADD r4,r4,r3
  LD r3,r4,0
  MODU r2,r2,r3
  LD r1,r0,#NAWK_A1
  CALL @nawk_set
  JMP @nawk_next

awk_mov:
  LD r1,r0,#NAWK_A2
  CALL @nawk_get
  ADD r2,r1,r0
  LD r1,r0,#NAWK_A1
  CALL @nawk_set
  JMP @nawk_next

awk_jlt:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  ADD r4,r1,r0
  LD r1,r0,#NAWK_A2
  CALL @nawk_get
  CMP r4,r1
  JMP[LT] @awk_take
  JMP @nawk_next

awk_jgt:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  ADD r4,r1,r0
  LD r1,r0,#NAWK_A2
  CALL @nawk_get
  CMP r4,r1
  JMP[GT] @awk_take
  JMP @nawk_next

awk_jeq:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  ADD r4,r1,r0
  LD r1,r0,#NAWK_A2
  CALL @nawk_get
  CMP r4,r1
  JMP[EQ] @awk_take
  JMP @nawk_next

awk_take:
  LD r1,r0,#NAWK_FL
  ST r1,r0,#NAWK_PC
  JMP @nawk_loop

; AWK_EMITBLK arg1=pointer reg arg2=count reg -> 4 LE bytes per word
awk_emitblk:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  ST r1,r0,#NAWK_BLKP
  LD r1,r0,#NAWK_A2
  CALL @nawk_get
  ST r1,r0,#NAWK_BLKN
eb_l:
  LD r3,r0,#NAWK_BLKN
  CMP r3,r0
  JMP[LE] @eb_done
  LD r2,r0,#NAWK_BLKP
  LD r4,r2,0
  LD r5,r0,#NAWK_OUTP
  MOVI r6,0
eb_b:
  MOVI r7,4
  CMP r6,r7
  JMP[GE] @eb_next
  STB r4,r5,0
  SHR r4,r4,8
  ADD r5,r5,r13
  ADD r6,r6,r13
  JMP @eb_b
eb_next:
  ST r5,r0,#NAWK_OUTP
  LD r2,r0,#NAWK_BLKP
  ADD r2,r2,r13
  ST r2,r0,#NAWK_BLKP
  LD r3,r0,#NAWK_BLKN
  SUB r3,r3,r13
  ST r3,r0,#NAWK_BLKN
  JMP @eb_l
eb_done:
  JMP @nawk_next

; AWK_PEEK arg1=dest arg2=pointer
awk_peek:
  LD r1,r0,#NAWK_A2
  CALL @nawk_get
  ADD r2,r1,r0
  LD r2,r2,0
  LD r1,r0,#NAWK_A1
  CALL @nawk_set
  JMP @nawk_next

; AWK_POKE arg1=pointer arg2=value
awk_poke:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  ADD r4,r1,r0
  LD r1,r0,#NAWK_A2
  CALL @nawk_get
  ST r1,r4,0
  JMP @nawk_next

; AWK_EMITZ arg1=count -> count zero bytes
awk_emitz:
  LD r1,r0,#NAWK_A1
  CALL @nawk_get
  ADD r2,r1,r0
  LD r3,r0,#NAWK_OUTP
  MOVI r4,0
ez_l:
  CMP r4,r2
  JMP[GE] @ez_done
  STB r0,r3,0
  ADD r3,r3,r13
  ADD r4,r4,r13
  JMP @ez_l
ez_done:
  ST r3,r0,#NAWK_OUTP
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

; ---- Thompson NFA over NaN payload states -------------------------------
; regex program: array of payloads [op:6|arg1:8|arg2:8|flags:10]
; ops REG_CHAR/ANY/CLASS consume one payload; SPLIT/JMP/SAVE/START/END are
; epsilon; MATCH accepts.  The set simulation is parallel, no backtracking.

rx_reset:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r0,r0,#NAWK_SETN
  ST r0,r0,#NAWK_WLN
  ST r0,r0,#NAWK_WLH
  ST r0,r0,#NAWK_MATCH
  LA r1,#NAWK_SEEN
  MOVI r2,32
rr_l:
  CMP r2,r0
  JMP[EQ] @rr_d
  ST r0,r1,0
  ADD r1,r1,r13
  SUB r2,r2,r13
  JMP @rr_l
rr_d:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; rx_seed r1=state -> add once to the closure worklist
rx_seed:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r2,r0,#NAWK_RXLEN
  CMP r1,r2
  JMP[GE] @rs_out
  LA r3,#NAWK_SEEN
  ADD r3,r3,r1
  LD r4,r3,0
  CMP r4,r0
  JMP[NE] @rs_out
  MOVI r4,1
  ST r4,r3,0
  LA r3,#NAWK_WL
  LD r4,r0,#NAWK_WLN
  ADD r3,r3,r4
  ST r1,r3,0
  ADD r4,r4,r13
  ST r4,r0,#NAWK_WLN
rs_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; rx_closure r1=position -> epsilon closure; consuming states land in SETA
rx_closure:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NAWK_RXPOS
rc_l:
  LD r1,r0,#NAWK_WLH
  LD r2,r0,#NAWK_WLN
  CMP r1,r2
  JMP[GE] @rc_done
  LA r3,#NAWK_WL
  ADD r3,r3,r1
  LD r4,r3,0
  ADD r1,r1,r13
  ST r1,r0,#NAWK_WLH
  LD r2,r0,#NAWK_RXPROG
  ADD r2,r2,r4
  LD r5,r2,0
  SHR r6,r5,26
  SHR r7,r5,18
  MOVI r10,0xFF
  BOOL.8 r7,r7,r10
  SHR r8,r5,10
  MOVI r10,0xFF
  BOOL.8 r8,r8,r10
  MOVI r10,0x3FF
  BOOL.8 r9,r5,r10
  MOVI r10,#REG_CHAR
  CMP r6,r10
  JMP[EQ] @rc_consume
  MOVI r10,#REG_ANY
  CMP r6,r10
  JMP[EQ] @rc_consume
  MOVI r10,#REG_CLASS
  CMP r6,r10
  JMP[EQ] @rc_consume
  MOVI r10,#REG_SPLIT
  CMP r6,r10
  JMP[EQ] @rc_split
  MOVI r10,#REG_JMP
  CMP r6,r10
  JMP[EQ] @rc_jmp
  MOVI r10,#REG_GREEDY
  CMP r6,r10
  JMP[EQ] @rc_jmp
  MOVI r10,#REG_SAVE
  CMP r6,r10
  JMP[EQ] @rc_save
  MOVI r10,#REG_START
  CMP r6,r10
  JMP[EQ] @rc_start
  MOVI r10,#REG_END
  CMP r6,r10
  JMP[EQ] @rc_end
  MOVI r10,#REG_MATCH
  CMP r6,r10
  JMP[EQ] @rc_match
  JMP @rc_l
rc_consume:
  LD r10,r0,#NAWK_SETN
  LA r11,#NAWK_SETA
  ADD r11,r11,r10
  ST r4,r11,0
  ADD r10,r10,r13
  ST r10,r0,#NAWK_SETN
  JMP @rc_l
rc_split:
  ADD r1,r7,r0
  CALL @rx_seed
  ADD r1,r8,r0
  CALL @rx_seed
  JMP @rc_l
rc_jmp:
  ADD r1,r7,r0
  CALL @rx_seed
  JMP @rc_l
rc_save:
  LA r1,#NAWK_SAVE
  ADD r1,r1,r7
  LD r2,r0,#NAWK_RXPOS
  ST r2,r1,0
  ADD r1,r8,r0
  CALL @rx_seed
  JMP @rc_l
rc_start:
  LD r1,r0,#NAWK_RXPOS
  CMP r1,r0
  JMP[NE] @rc_l
  ADD r1,r7,r0
  CALL @rx_seed
  JMP @rc_l
rc_end:
  LD r1,r0,#NAWK_RXPOS
  LD r2,r0,#NAWK_CURNF
  CMP r1,r2
  JMP[NE] @rc_l
  ADD r1,r7,r0
  CALL @rx_seed
  JMP @rc_l
rc_match:
  MOVI r1,1
  ST r1,r0,#NAWK_MATCH
  JMP @rc_l
rc_done:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; rx_class_match r1=class index r2=payload -> r1=1/0
rx_class_match:
  LD r3,r0,#NAWK_CLSTAB
  SHL r4,r1,1
  ADD r3,r3,r4
  LD r5,r3,0
  LD r6,r3,1
  MOVI r7,0
cm_l:
  CMP r7,r6
  JMP[GE] @cm_no
  SHL r8,r7,1
  ADD r8,r5,r8
  LD r9,r8,0
  LD r10,r8,1
  CMP r2,r9
  JMP[LT] @cm_next
  CMP r2,r10
  JMP[GT] @cm_next
  MOVI r1,1
  RET
cm_next:
  ADD r7,r7,r13
  JMP @cm_l
cm_no:
  MOVI r1,0
  RET

; AWK_RMATCH arg1=regex table index arg2=hit pc
awk_rmatch:
  LD r1,r0,#NAWK_A1
  LD r2,r0,#NAWK_RXTAB
  SHL r1,r1,1
  ADD r2,r2,r1
  LD r1,r2,0
  ST r1,r0,#NAWK_RXPROG
  LD r1,r2,1
  ST r1,r0,#NAWK_RXLEN
  ST r0,r0,#NAWK_RXSN
rm_s:
  LD r1,r0,#NAWK_RXSN
  LD r2,r0,#NAWK_CURNF
  CMP r1,r2
  JMP[GE] @rm_miss
  ST r0,r0,#NAWK_HIT
  CALL @rx_reset
  MOVI r1,0
  CALL @rx_seed
  LD r1,r0,#NAWK_RXSN
  CALL @rx_closure
  LD r1,r0,#NAWK_MATCH
  CMP r1,r0
  JMP[EQ] @rm_first_nomatch
  MOVI r1,1
  ST r1,r0,#NAWK_HIT
rm_first_nomatch:
  LD r1,r0,#NAWK_SETN
  CMP r1,r0
  JMP[EQ] @rm_check
  LD r7,r0,#NAWK_SETN
  ST r7,r0,#NAWK_AN
  LA r8,#NAWK_SETA
  LA r9,#NAWK_SETB
  MOVI r10,0
rm_copy:
  CMP r10,r7
  JMP[GE] @rm_copy_d
  ADD r11,r8,r10
  LD r12,r11,0
  ADD r11,r9,r10
  ST r12,r11,0
  ADD r10,r10,r13
  JMP @rm_copy
rm_copy_d:
  LD r1,r0,#NAWK_RXSN
  ST r1,r0,#NAWK_POS
rm_p:
  LD r1,r0,#NAWK_POS
  LD r2,r0,#NAWK_CURNF
  CMP r1,r2
  JMP[GE] @rm_check
  CALL @rx_reset
  ST r0,r0,#NAWK_I
rm_states:
  LD r1,r0,#NAWK_I
  LD r2,r0,#NAWK_AN
  CMP r1,r2
  JMP[GE] @rm_states_d
  LA r3,#NAWK_SETB
  ADD r3,r3,r1
  LD r4,r3,0
  LD r5,r0,#NAWK_RXPROG
  ADD r5,r5,r4
  LD r6,r5,0
  SHR r7,r6,26
  SHR r8,r6,18
  MOVI r9,0xFF
  BOOL.8 r8,r8,r9
  MOVI r9,0x3FF
  BOOL.8 r9,r6,r9
  LD r10,r0,#NAWK_CUREC
  LD r11,r0,#NAWK_POS
  ADD r10,r10,r11
  LD r10,r10,0
  MOVI r11,#REG_CHAR
  CMP r7,r11
  JMP[EQ] @rm_char
  MOVI r11,#REG_ANY
  CMP r7,r11
  JMP[EQ] @rm_any
  MOVI r11,#REG_CLASS
  CMP r7,r11
  JMP[EQ] @rm_class
  JMP @rm_st_next
rm_char:
  CMP r10,r9
  JMP[NE] @rm_st_next
  ADD r1,r8,r0
  CALL @rx_seed
  JMP @rm_st_next
rm_any:
  ADD r1,r8,r0
  CALL @rx_seed
  JMP @rm_st_next
rm_class:
  ADD r11,r8,r0
  ADD r1,r9,r0
  ADD r2,r10,r0
  CALL @rx_class_match
  CMP r1,r0
  JMP[EQ] @rm_st_next
  ADD r1,r11,r0
  CALL @rx_seed
  JMP @rm_st_next
rm_st_next:
  LD r1,r0,#NAWK_I
  ADD r1,r1,r13
  ST r1,r0,#NAWK_I
  JMP @rm_states
rm_states_d:
  LD r1,r0,#NAWK_WLN
  CMP r1,r0
  JMP[EQ] @rm_check
  LD r1,r0,#NAWK_POS
  ADD r1,r1,r13
  CALL @rx_closure
  LD r1,r0,#NAWK_MATCH
  CMP r1,r0
  JMP[EQ] @rm_no_match_step
  MOVI r1,1
  ST r1,r0,#NAWK_HIT
rm_no_match_step:
  LD r7,r0,#NAWK_SETN
  ST r7,r0,#NAWK_AN
  LA r8,#NAWK_SETA
  LA r9,#NAWK_SETB
  MOVI r10,0
rm_copy2:
  CMP r10,r7
  JMP[GE] @rm_copy2_d
  ADD r11,r8,r10
  LD r12,r11,0
  ADD r11,r9,r10
  ST r12,r11,0
  ADD r10,r10,r13
  JMP @rm_copy2
rm_copy2_d:
  LD r1,r0,#NAWK_POS
  ADD r1,r1,r13
  ST r1,r0,#NAWK_POS
  JMP @rm_p
rm_check:
  LD r1,r0,#NAWK_HIT
  CMP r1,r0
  JMP[NE] @rm_hit
  JMP @rm_next_s
rm_next_s:
  LD r1,r0,#NAWK_RXSN
  ADD r1,r1,r13
  ST r1,r0,#NAWK_RXSN
  JMP @rm_s
rm_hit:
  LD r1,r0,#NAWK_A2
  ST r1,r0,#NAWK_PC
  JMP @nawk_loop
rm_miss:
  JMP @nawk_next

; nawk_encode_text r1=raw byte payloads r2=dst -> r1=record count.
; Lines end at LF; fields end at space/tab/LF.  ASCII digits accumulate a
; numeric payload; other field bytes leave the value at zero.  Output is
; [nf, field...] records terminated by nf=0.  No string copy into the
; engine: the records are payload slices already.
nawk_encode_text:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r2,r0,#NAWK_EREC
  ADD r3,r2,r13
  ST r3,r0,#NAWK_EDST
  ST r0,r0,#NAWK_ENF
  ST r0,r0,#NAWK_EVAL
  ST r0,r0,#NAWK_EIN
  ST r0,r0,#NAWK_ECNT
et_l:
  LD r4,r1,0
  CMP r4,r0
  JMP[EQ] @et_eof
  MOVI r5,10
  CMP r4,r5
  JMP[EQ] @et_nl
  MOVI r5,32
  CMP r4,r5
  JMP[EQ] @et_space
  MOVI r5,9
  CMP r4,r5
  JMP[EQ] @et_space
  MOVI r5,1
  ST r5,r0,#NAWK_EIN
  MOVI r5,48
  CMP r4,r5
  JMP[LT] @et_next
  MOVI r5,57
  CMP r4,r5
  JMP[GT] @et_next
  ADDI r4,r4,-48
  LD r5,r0,#NAWK_EVAL
  MOVI r6,10
  MUL r5,r5,r6
  ADD r5,r5,r4
  ST r5,r0,#NAWK_EVAL
et_next:
  ADD r1,r1,r13
  JMP @et_l
et_space:
  LD r5,r0,#NAWK_EIN
  CMP r5,r0
  JMP[EQ] @et_space_skip
  CALL @et_flush
et_space_skip:
  ADD r1,r1,r13
  JMP @et_l
et_nl:
  LD r5,r0,#NAWK_EIN
  CMP r5,r0
  JMP[EQ] @et_nl_nof
  CALL @et_flush
et_nl_nof:
  LD r6,r0,#NAWK_EREC
  LD r5,r0,#NAWK_ENF
  ST r5,r6,0
  LD r6,r0,#NAWK_EDST
  ST r6,r0,#NAWK_EREC
  ADD r6,r6,r13
  ST r6,r0,#NAWK_EDST
  ST r0,r0,#NAWK_ENF
  ADD r1,r1,r13
  LD r5,r0,#NAWK_ECNT
  ADD r5,r5,r13
  ST r5,r0,#NAWK_ECNT
  JMP @et_l
et_eof:
  LD r5,r0,#NAWK_EIN
  CMP r5,r0
  JMP[EQ] @et_eof_nof
  CALL @et_flush
et_eof_nof:
  LD r5,r0,#NAWK_ENF
  CMP r5,r0
  JMP[EQ] @et_eof_norec
  LD r6,r0,#NAWK_EREC
  ST r5,r6,0
  LD r5,r0,#NAWK_ECNT
  ADD r5,r5,r13
  ST r5,r0,#NAWK_ECNT
et_eof_norec:
  LD r6,r0,#NAWK_EDST
  ST r0,r6,0
  LD r1,r0,#NAWK_ECNT
  SUB r14,r14,r13
  LD r15,r14,0
  RET

et_flush:
  LD r6,r0,#NAWK_EDST
  LD r7,r0,#NAWK_EVAL
  ST r7,r6,0
  ADD r6,r6,r13
  ST r6,r0,#NAWK_EDST
  LD r7,r0,#NAWK_ENF
  ADD r7,r7,r13
  ST r7,r0,#NAWK_ENF
  ST r0,r0,#NAWK_EVAL
  ST r0,r0,#NAWK_EIN
  RET

; nawk_encode_lines r1=raw byte payloads r2=dst -> r1=record count.
; One record per LF line: [len, byte payloads...].  No field splitting and
; no numeric conversion; the matcher sees the characters as payloads.
nawk_encode_lines:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r2,r0,#NAWK_LREC
  ADD r3,r2,r13
  ST r3,r0,#NAWK_LDST
  ST r0,r0,#NAWK_LN
  ST r0,r0,#NAWK_LCNT
nl_l:
  LD r4,r1,0
  CMP r4,r0
  JMP[EQ] @nl_eof
  MOVI r5,10
  CMP r4,r5
  JMP[EQ] @nl_nl
  LD r6,r0,#NAWK_LDST
  ST r4,r6,0
  ADD r6,r6,r13
  ST r6,r0,#NAWK_LDST
  LD r6,r0,#NAWK_LN
  ADD r6,r6,r13
  ST r6,r0,#NAWK_LN
  ADD r1,r1,r13
  JMP @nl_l
nl_nl:
  LD r6,r0,#NAWK_LREC
  LD r5,r0,#NAWK_LN
  ST r5,r6,0
  LD r6,r0,#NAWK_LDST
  ST r6,r0,#NAWK_LREC
  ADD r6,r6,r13
  ST r6,r0,#NAWK_LDST
  ST r0,r0,#NAWK_LN
  ADD r1,r1,r13
  LD r5,r0,#NAWK_LCNT
  ADD r5,r5,r13
  ST r5,r0,#NAWK_LCNT
  JMP @nl_l
nl_eof:
  LD r5,r0,#NAWK_LN
  CMP r5,r0
  JMP[EQ] @nl_end
  LD r6,r0,#NAWK_LREC
  ST r5,r6,0
  LD r6,r0,#NAWK_LDST
  ST r6,r0,#NAWK_LREC
  ADD r6,r6,r13
  ST r6,r0,#NAWK_LDST
  LD r5,r0,#NAWK_LCNT
  ADD r5,r5,r13
  ST r5,r0,#NAWK_LCNT
nl_end:
  LD r6,r0,#NAWK_LDST
  ST r0,r6,0
  LD r1,r0,#NAWK_LCNT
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

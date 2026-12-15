; mkprog.nas - named program-file store for NaN word images.
;
; A store is a 16-word header followed by a fixed 16-word directory and a
; payload area.  Names are packed four bytes per word (little end first), so
; every name is at most 16 bytes.  Payloads are raw NaN words in caller order.
;
; Header (word offsets from the store base):
;   0  magic "NPG1" (0x3147504E)
;   1  entry count
;   2  entry capacity (1..4096)
;   3  next free word address (absolute)
;   4  payload base word address (absolute)
;   5..15 zero
;
; Entry (16 words at base+16+index*16):
;   0  name length (1..16)
;   1  payload word count
;   2  payload word address (absolute)
;   3  entry pc (word offset within the payload)
;   4..7 name, four bytes per word
;   8..15 zero
;
; mkprog_format r1=base r2=capacity -> r1=0 ok / 1 bad
; mkprog_find   r1=base r2=name bytes r3=name length -> r1=entry / 0 missing
; mkprog_add    r1=base r2=name bytes r3=name length r4=payload words
;               r5=payload count r6=entry pc r7=limit (exclusive word)
;               -> r1=0 ok / 1 bad / 2 full / 3 duplicate / 4 limit
; mkprog_get    r1=base r2=name bytes r3=name length
;               -> r1=payload r2=count r3=entry pc / r1=0 missing
.equ MKP_MAGIC 0x3147504E

mkprog_format:
  MOVI r3,1
  CMP r2,r3
  JMP[LT] @mpf_bad
  MOVI r3,4096
  CMP r2,r3
  JMP[GT] @mpf_bad
  MOVI r3,4096
  CMP r1,r3
  JMP[LT] @mpf_bad
  LA r4,#MKP_MAGIC
  ST r4,r1,0
  ST r0,r1,1
  ST r2,r1,2
  MOVI r5,16
  MUL r6,r2,r5
  ADD r6,r6,r5
  ADD r6,r6,r1
  ST r6,r1,3
  ST r6,r1,4
  ; zero header tail and the whole directory
  ADDI r7,r1,5
mpf_z:
  CMP r7,r6
  JMP[GE] @mpf_ok
  ST r0,r7,0
  ADDI r7,r7,1
  JMP @mpf_z
mpf_ok:
  MOVI r1,0
  RET
mpf_bad:
  MOVI r1,1
  RET

; compare r3 bytes at byte pointer r2 with the packed name in entry r8
; clobbers r6,r7,r10,r11,r12; returns r1=1 equal / 0 different, advances r8? no
mkprog_nameeq:
  MOVI r10,0
mpn_l:
  CMP r10,r3
  JMP[GE] @mpn_yes
  ADD r6,r2,r10
  LDB r6,r6,0
  MOVI r7,4
  DIVU r11,r10,r7
  ADDI r11,r11,4
  ADD r11,r11,r8
  LD r12,r11,0
  MOVI r7,3
  BOOL.8 r7,r10,r7
  CMP r7,r0
  JMP[EQ] @mpn_sh0
  MOVI r11,1
  CMP r7,r11
  JMP[EQ] @mpn_sh8
  MOVI r11,2
  CMP r7,r11
  JMP[EQ] @mpn_sh16
  SHR r12,r12,24
  JMP @mpn_got
mpn_sh16:
  SHR r12,r12,16
  JMP @mpn_got
mpn_sh8:
  SHR r12,r12,8
  JMP @mpn_got
mpn_sh0:
mpn_got:
  MOVI r7,255
  BOOL.8 r12,r12,r7
  CMP r6,r12
  JMP[NE] @mpn_no
  ADDI r10,r10,1
  JMP @mpn_l
mpn_yes:
  MOVI r1,1
  RET
mpn_no:
  MOVI r1,0
  RET

mkprog_find:
  ST r15,r14,0
  ADD r14,r14,r13
  LA r4,#MKP_MAGIC
  LD r5,r1,0
  CMP r5,r4
  JMP[NE] @mpn_notfound
  CMP r3,r0
  JMP[EQ] @mpn_notfound
  MOVI r4,16
  CMP r3,r4
  JMP[GT] @mpn_notfound
  LD r5,r1,1
  MOVI r7,0
  ADDI r8,r1,16
mpn_loop:
  CMP r7,r5
  JMP[GE] @mpn_notfound
  LD r9,r8,0
  CMP r9,r3
  JMP[NE] @mpn_next
  CALL @mkprog_nameeq
  CMP r1,r0
  JMP[EQ] @mpn_next
  ADD r1,r8,r0
  JMP @mpn_ret
mpn_next:
  ADDI r7,r7,1
  ADDI r8,r8,16
  JMP @mpn_loop
mpn_notfound:
  MOVI r1,0
mpn_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

mkprog_add:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r14,0
  ST r2,r14,1
  ST r3,r14,2
  ST r4,r14,3
  ST r5,r14,4
  ST r6,r14,5
  ST r7,r14,6
  MOVI r8,1
  CMP r3,r8
  JMP[LT] @mpa_bad
  MOVI r8,16
  CMP r3,r8
  JMP[GT] @mpa_bad
  LA r8,#MKP_MAGIC
  LD r9,r1,0
  CMP r9,r8
  JMP[NE] @mpa_bad
  ADDI r14,r14,7
  CALL @mkprog_find
  ADDI r14,r14,-7
  CMP r1,r0
  JMP[NE] @mpa_dup
  LD r1,r14,0
  LD r8,r1,1
  LD r9,r1,2
  CMP r8,r9
  JMP[GE] @mpa_full
  LD r7,r14,6
  LD r9,r1,3
  LD r5,r14,4
  ADD r10,r9,r5
  CMP r10,r7
  JMP[GT] @mpa_limit
  ; copy payload to the free area
  LD r4,r14,3
  MOVI r10,0
mpa_cp:
  CMP r10,r5
  JMP[GE] @mpa_cpd
  ADD r11,r4,r10
  LD r11,r11,0
  ADD r12,r9,r10
  ST r11,r12,0
  ADDI r10,r10,1
  JMP @mpa_cp
mpa_cpd:
  ; entry address = base + 16 + count*16
  LD r1,r14,0
  LD r2,r14,1
  LD r3,r14,2
  LD r5,r14,4
  LD r6,r14,5
  LD r8,r1,1
  MOVI r10,16
  MUL r8,r8,r10
  MOVI r10,16
  ADD r8,r8,r10
  ADD r8,r8,r1
  ST r3,r8,0
  ST r5,r8,1
  ST r9,r8,2
  ST r6,r8,3
  ST r0,r8,4
  ST r0,r8,5
  ST r0,r8,6
  ST r0,r8,7
  ST r0,r8,8
  ST r0,r8,9
  ST r0,r8,10
  ST r0,r8,11
  ST r0,r8,12
  ST r0,r8,13
  ST r0,r8,14
  ST r0,r8,15
  ; pack the name
  MOVI r10,0
mpa_pk:
  CMP r10,r3
  JMP[GE] @mpa_pkd
  MOVI r11,4
  DIVU r12,r10,r11
  ADDI r12,r12,4
  ADD r12,r12,r8
  LD r7,r12,0
  MOVI r9,3
  BOOL.8 r9,r10,r9
  CMP r9,r0
  JMP[EQ] @mpa_sh0
  MOVI r11,1
  CMP r9,r11
  JMP[EQ] @mpa_sh8
  MOVI r11,2
  CMP r9,r11
  JMP[EQ] @mpa_sh16
  ADD r11,r2,r10
  LDB r11,r11,0
  SHL r11,r11,24
  JMP @mpa_or
mpa_sh16:
  ADD r11,r2,r10
  LDB r11,r11,0
  SHL r11,r11,16
  JMP @mpa_or
mpa_sh8:
  ADD r11,r2,r10
  LDB r11,r11,0
  SHL r11,r11,8
  JMP @mpa_or
mpa_sh0:
  ADD r11,r2,r10
  LDB r11,r11,0
mpa_or:
  BOOL.14 r7,r7,r11
  ST r7,r12,0
  ADDI r10,r10,1
  JMP @mpa_pk
mpa_pkd:
  ; count++ and next += count
  LD r1,r14,0
  LD r8,r1,1
  ADDI r8,r8,1
  ST r8,r1,1
  LD r9,r1,3
  LD r5,r14,4
  ADD r9,r9,r5
  ST r9,r1,3
  MOVI r1,0
  JMP @mpa_ret
mpa_bad:
  MOVI r1,1
  JMP @mpa_ret
mpa_full:
  MOVI r1,2
  JMP @mpa_ret
mpa_dup:
  MOVI r1,3
  JMP @mpa_ret
mpa_limit:
  MOVI r1,4
mpa_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

mkprog_get:
  ST r15,r14,0
  ADD r14,r14,r13
  CALL @mkprog_find
  CMP r1,r0
  JMP[EQ] @mpg_miss
  LD r2,r1,1
  LD r3,r1,3
  LD r1,r1,2
  JMP @mpg_ret
mpg_miss:
  MOVI r1,0
mpg_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

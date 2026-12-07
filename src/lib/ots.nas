; ots.nas - NaN-native Winternitz-4 OTS over SHA-256 (replaces ots.awk math).
;
; Binary bytes are one char per word.  Work layout (r6):
;   +0    msg (88)
;   +88   h (32)
;   +120  cur (32)
;   +152  pk (67*32 = 2144)
;   +2296 digits (67)
;
; ots_sign_bin: r1=master32 r2=root32 r3=sig2144 r4=pub32 r5=kid16 r6=work
; ots_verify_bin: r1=root32 r2=sig2144 r3=pub32 r4=work -> r1=1/0
.equ O_MASTER 0xF0D00
.equ O_ROOT   0xF0D01
.equ O_SIG    0xF0D02
.equ O_PUB    0xF0D03
.equ O_KID    0xF0D04
.equ O_WORK   0xF0D05
.equ O_D      0xF0D06
ots_dom:
 .word 78,97,78,48,83,45,70,49,54,98,45,79,84,83,45,115,107,45,118,49

; ---- digits
; r1=root32 r2=digits67
ots_digits:
  MOVI r3,0
  MOVI r4,0
od_l:
  MOVI r5,64
  CMP r3,r5
  JMP[GE] @od_ck
  MOVI r5,2
  DIVU r6,r3,r5
  ADD r6,r1,r6
  LD r6,r6,0
  MODU r7,r3,r5
  CMP r7,r0
  JMP[NE] @od_low
  SHR r7,r6,4
  JMP @od_st
od_low:
  MOVI r7,15
  BOOL.8 r7,r6,r7
od_st:
  ADD r5,r2,r3
  ST r7,r5,0
  MOVI r5,15
  SUB r5,r5,r7
  ADD r4,r4,r5
  ADD r3,r3,r13
  JMP @od_l
od_ck:
  MOVI r5,256
  DIVU r6,r4,r5
  MOVI r5,15
  BOOL.8 r6,r6,r5
  ADD r5,r2,r3
  ST r6,r5,0
  ADD r3,r3,r13
  MOVI r5,16
  DIVU r6,r4,r5
  MOVI r5,15
  BOOL.8 r6,r6,r5
  ADD r5,r2,r3
  ST r6,r5,0
  ADD r3,r3,r13
  MOVI r5,15
  BOOL.8 r6,r4,r5
  ADD r5,r2,r3
  ST r6,r5,0
  RET

; ---- le32 r1=value r2=dst
ots_le32:
  MOVI r3,255
  BOOL.8 r4,r1,r3
  ST r4,r2,0
  SHR r4,r1,8
  BOOL.8 r4,r4,r3
  ST r4,r2,1
  SHR r4,r1,16
  BOOL.8 r4,r4,r3
  ST r4,r2,2
  SHR r4,r1,24
  BOOL.8 r4,r4,r3
  ST r4,r2,3
  RET

; ---- copy r1=src r2=dst r3=len
ots_copy:
  MOVI r4,0
oc_l:
  CMP r4,r3
  JMP[GE] @oc_d
  ADD r5,r1,r4
  LD r5,r5,0
  ADD r6,r2,r4
  ST r5,r6,0
  ADD r4,r4,r13
  JMP @oc_l
oc_d:
  RET

; ---- save cur to sig[i]
ots_save_sig:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r1,r0,#O_WORK
  MOVI r2,120
  ADD r1,r1,r2
  LD r2,r0,#O_SIG
  ADD r3,r10,r0
  MOVI r4,32
  MUL r4,r3,r4
  ADD r2,r2,r4
  MOVI r3,32
  CALL @ots_copy
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- sign
ots_sign_bin:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ST r1,r0,#O_MASTER
  ST r2,r0,#O_ROOT
  ST r3,r0,#O_SIG
  ST r4,r0,#O_PUB
  ST r5,r0,#O_KID
  ST r6,r0,#O_WORK
  ; digits
  ADD r1,r2,r0
  ADD r2,r6,r0
  MOVI r3,2296
  ADD r2,r2,r3
  CALL @ots_digits
  MOVI r10,0
os_loop:
  MOVI r1,67
  CMP r10,r1
  JMP[GE] @os_final
  ; msg = master||root||le32(i)||domain
  LD r1,r0,#O_MASTER
  LD r2,r0,#O_WORK
  MOVI r3,32
  CALL @ots_copy
  LD r1,r0,#O_ROOT
  LD r2,r0,#O_WORK
  MOVI r3,32
  ADD r2,r2,r3
  MOVI r3,32
  CALL @ots_copy
  LD r2,r0,#O_WORK
  MOVI r3,64
  ADD r2,r2,r3
  ADD r1,r10,r0
  CALL @ots_le32
  LA r1,@ots_dom
  LD r2,r0,#O_WORK
  MOVI r3,68
  ADD r2,r2,r3
  MOVI r3,20
  CALL @ots_copy
  ; h = sha256(msg,88)
  LD r1,r0,#O_WORK
  MOVI r2,88
  LD r3,r0,#O_WORK
  MOVI r4,88
  ADD r3,r3,r4
  CALL @sha256
  ; cur = h
  LD r1,r0,#O_WORK
  MOVI r2,88
  ADD r1,r1,r2
  LD r2,r0,#O_WORK
  MOVI r3,120
  ADD r2,r2,r3
  MOVI r3,32
  CALL @ots_copy
  ; digit
  LD r1,r0,#O_WORK
  MOVI r2,2296
  ADD r1,r1,r2
  ADD r1,r1,r10
  LD r1,r1,0
  ST r1,r0,#O_D
  CMP r1,r0
  JMP[NE] @os_chain0
  CALL @ots_save_sig
os_chain0:
  MOVI r11,1
os_chain:
  MOVI r1,15
  CMP r11,r1
  JMP[GT] @os_pk
  LD r1,r0,#O_WORK
  MOVI r2,120
  ADD r1,r1,r2
  MOVI r2,32
  ADD r3,r1,r0
  CALL @sha256
  LD r1,r0,#O_D
  CMP r11,r1
  JMP[NE] @os_nosave
  CALL @ots_save_sig
os_nosave:
  ADD r11,r11,r13
  JMP @os_chain
os_pk:
  ; pk[i] = cur
  LD r1,r0,#O_WORK
  MOVI r2,120
  ADD r1,r1,r2
  LD r2,r0,#O_WORK
  MOVI r3,152
  ADD r2,r2,r3
  MOVI r4,32
  MUL r4,r10,r4
  ADD r2,r2,r4
  MOVI r3,32
  CALL @ots_copy
  ADD r10,r10,r13
  JMP @os_loop
os_final:
  LD r1,r0,#O_WORK
  MOVI r2,152
  ADD r1,r1,r2
  MOVI r2,2144
  LD r3,r0,#O_PUB
  CALL @sha256
  LD r1,r0,#O_PUB
  LD r2,r0,#O_KID
  MOVI r3,16
  CALL @ots_copy
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- verify r1=root32 r2=sig2144 r3=pub32 r4=work -> r1=1/0
ots_verify_bin:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ST r1,r0,#O_ROOT
  ST r2,r0,#O_SIG
  ST r3,r0,#O_PUB
  ST r4,r0,#O_WORK
  ADD r1,r1,r0
  ADD r2,r4,r0
  MOVI r3,2296
  ADD r2,r2,r3
  CALL @ots_digits
  MOVI r10,0
ov_loop:
  MOVI r1,67
  CMP r10,r1
  JMP[GE] @ov_final
  ; cur = sig[i]
  LD r1,r0,#O_SIG
  MOVI r2,32
  MUL r2,r10,r2
  ADD r1,r1,r2
  LD r2,r0,#O_WORK
  MOVI r3,120
  ADD r2,r2,r3
  MOVI r3,32
  CALL @ots_copy
  ; need = 15 - digit
  LD r1,r0,#O_WORK
  MOVI r2,2296
  ADD r1,r1,r2
  ADD r1,r1,r10
  LD r1,r1,0
  MOVI r2,15
  SUB r11,r2,r1
  MOVI r12,0
ov_chain:
  CMP r12,r11
  JMP[GE] @ov_pk
  LD r1,r0,#O_WORK
  MOVI r2,120
  ADD r1,r1,r2
  MOVI r2,32
  ADD r3,r1,r0
  CALL @sha256
  ADD r12,r12,r13
  JMP @ov_chain
ov_pk:
  LD r1,r0,#O_WORK
  MOVI r2,120
  ADD r1,r1,r2
  LD r2,r0,#O_WORK
  MOVI r3,152
  ADD r2,r2,r3
  MOVI r4,32
  MUL r4,r10,r4
  ADD r2,r2,r4
  MOVI r3,32
  CALL @ots_copy
  ADD r10,r10,r13
  JMP @ov_loop
ov_final:
  LD r1,r0,#O_WORK
  MOVI r2,152
  ADD r1,r1,r2
  MOVI r2,2144
  LD r3,r0,#O_WORK
  MOVI r4,88
  ADD r3,r3,r4
  CALL @sha256
  ; compare 32
  LD r1,r0,#O_WORK
  MOVI r2,88
  ADD r1,r1,r2
  LD r2,r0,#O_PUB
  MOVI r3,0
ov_cmp:
  MOVI r4,32
  CMP r3,r4
  JMP[GE] @ov_ok
  ADD r4,r1,r3
  LD r4,r4,0
  ADD r5,r2,r3
  LD r5,r5,0
  CMP r4,r5
  JMP[NE] @ov_bad
  ADD r3,r3,r13
  JMP @ov_cmp
ov_ok:
  MOVI r1,1
  JMP @ov_ret
ov_bad:
  MOVI r1,0
ov_ret:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

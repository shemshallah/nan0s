; f64.nas - IEEE-754 binary64 helpers for ABI64 phase 6.
;
; Values are (lo,hi) word pairs in increasing memory order: word 0 holds the
; low 32 bits, word 1 the high 32 bits.  Conversion entries take/return
; r1=lo, r2=hi unless noted.  Helpers may clobber r3..r12; r13/r14/r15 keep
; their normal meaning.  This slice covers bit layout, f32<->f64, integer
; conversions, classification and sign/abs; arithmetic lands on top of the
; same layout.
.equ F64_SIGN    0x80000000
.equ F64_EXP     0x7FF00000
.equ F64_FRAC    0x000FFFFF
.equ F64_QNAN    0x7FF80000
.equ F64_INF     0x7FF00000
.equ F64_F32_INF 0x7F800000
.equ F64_F32_QNAN 0x7FC00000

; f64_f2d: r1=f32 bits -> r1=low word, r2=high word
f64_f2d:
SHR r3,r1,31
SHL r3,r3,31          ; sign bit in the high word
SHR r4,r1,23
MOVI r5,255
BOOL.8 r4,r4,r5          ; exponent
LA r5,0x007FFFFF
BOOL.8 r6,r1,r5          ; fraction
MOVI r5,255
CMP r4,r5
JMP[EQ] @f64f_special
CMP r4,r0
JMP[EQ] @f64f_sub
; normal: exp64 = exp - 127 + 1023
ADDI r5,r4,-127
ADDI r5,r5,1023
SHL r5,r5,20
SHR r7,r6,3
BOOL.14 r5,r5,r7
BOOL.14 r2,r3,r5
SHL r1,r6,29
RET
f64f_sub:
CMP r6,r0
JMP[NE] @f64f_subn
ADD r2,r3,r0
MOVI r1,0
RET
f64f_subn:
; normalize the f32 subnormal: n=leading zeros before bit 23
MOVI r7,0
LA r8,0x00800000
f64f_sl:
BOOL.8 r9,r6,r8
CMP r9,r0
JMP[NE] @f64f_sd
SHL r6,r6,1
ADD r7,r7,r13
JMP @f64f_sl
f64f_sd:
MOVI r5,897           ; 1 - 127 - n + 1023, n is subtracted below
SUB r5,r5,r7
SHL r5,r5,20
LA r9,0x007FFFFF
BOOL.8 r6,r6,r9
SHR r7,r6,3
BOOL.14 r5,r5,r7
BOOL.14 r2,r3,r5
SHL r1,r6,29
RET
f64f_special:
CMP r6,r0
JMP[NE] @f64f_nan
LA r5,0x7FF00000
BOOL.14 r2,r3,r5
MOVI r1,0
RET
f64f_nan:
LA r5,0x7FF80000
BOOL.14 r2,r3,r5
SHR r7,r6,3
BOOL.14 r2,r2,r7
SHL r1,r6,29
RET

; f64_d2f: r1=low word, r2=high word -> r1=f32 bits
f64_d2f:
SHR r3,r2,31
SHL r3,r3,31          ; f32 sign
SHR r4,r2,20
MOVI r5,0x7FF
BOOL.8 r4,r4,r5          ; binary64 exponent
LA r5,0x000FFFFF
BOOL.8 r6,r2,r5          ; fraction high 20 bits
MOVI r5,0x7FF
CMP r4,r5
JMP[EQ] @f64d_special
CMP r4,r0
JMP[EQ] @f64d_zero
; normal: e32 = exp - 1023 + 127
ADDI r5,r4,-1023
ADDI r5,r5,127
CMPS r5,r0
JMP[LE] @f64d_sub
LA r7,0x00800000     ; implicit bit at bit 23 after >>29
SHL r8,r6,3
SHR r9,r1,29
BOOL.14 r7,r7,r8
BOOL.14 r7,r7,r9            ; mantissa candidate
LA r8,0x007FFFFF
BOOL.8 r7,r7,r8
LA r8,0x1FFFFFFF
BOOL.8 r8,r1,r8           ; remainder bits below 29
LA r9,0x10000000     ; half = 1<<28
CMP r8,r9
JMP[GT] @f64d_round
JMP[LT] @f64d_pack
MOVI r9,1
BOOL.8 r9,r7,r9
CMP r9,r0
JMP[EQ] @f64d_pack
f64d_round:
ADD r7,r7,r13
LA r8,0x00800000
CMP r7,r8
JMP[NE] @f64d_pack
MOVI r7,0
ADD r5,r5,r13
f64d_pack:
MOVI r8,255
CMP r5,r8
JMP[GE] @f64d_inf
SHL r5,r5,23
BOOL.14 r5,r5,r7
BOOL.14 r1,r3,r5
RET
f64d_sub:
; binary64 values below the f32 normal range: round to a f32 subnormal.
; m = (1<<52)|frac is held as (r6:r1); shift right by sh=1-e32+29.
LA r12,0x00100000
BOOL.14 r6,r6,r12          ; implicit bit
MOVI r7,1
SUB r7,r0,r5          ; -e32
ADD r7,r7,r13
ADDI r7,r7,29         ; sh
MOVI r8,0             ; guard
MOVI r9,0             ; sticky
MOVI r10,0
f64d_sl:
CMP r10,r7
JMP[GE] @f64d_sd
BOOL.8 r11,r1,r13
CMP r11,r0
JMP[EQ] @f64d_sn
CMP r10,r7
ADDI r12,r7,-1
CMP r10,r12
JMP[EQ] @f64d_sg
BOOL.14 r9,r9,r13
JMP @f64d_sn
f64d_sg:
ADD r8,r8,r13
f64d_sn:
SHR r1,r1,1
SHR r11,r6,1
SHL r12,r6,31
BOOL.14 r1,r1,r12
ADD r6,r11,r0
ADD r10,r10,r13
JMP @f64d_sl
f64d_sd:
; round to nearest even
CMP r8,r0
JMP[EQ] @f64d_sp
CMP r9,r0
JMP[NE] @f64d_sup
BOOL.8 r11,r1,r13
CMP r11,r0
JMP[EQ] @f64d_sp
f64d_sup:
ADD r1,r1,r13
f64d_sp:
BOOL.14 r1,r3,r1
RET
f64d_zero:
BOOL.14 r1,r3,r0
RET
f64d_special:
BOOL.14 r7,r6,r1
CMP r7,r0
JMP[NE] @f64d_nan
LA r5,0x7F800000
BOOL.14 r1,r3,r5
RET
f64d_nan:
ADD r9,r1,r0
LA r5,0x7FC00000
BOOL.14 r1,r3,r5
SHL r7,r6,3
SHR r8,r9,29
BOOL.14 r1,r1,r7
BOOL.14 r1,r1,r8
RET
f64d_inf:
BOOL.14 r1,r3,r0
LA r5,0x7F800000
BOOL.14 r1,r3,r5
RET

; f64_isnan: r1=lo r2=hi -> r1=1/0
f64_isnan:
SHR r3,r2,20
MOVI r4,0x7FF
BOOL.8 r3,r3,r4
CMP r3,r4
JMP[NE] @f64n_no
LA r4,0x000FFFFF
BOOL.8 r4,r2,r4
BOOL.14 r4,r4,r1
CMP r4,r0
JMP[EQ] @f64n_no
MOVI r1,1
RET
f64n_no:
MOVI r1,0
RET

; f64_isinf: r1=lo r2=hi -> r1=1/0
f64_isinf:
SHR r3,r2,20
MOVI r4,0x7FF
BOOL.8 r3,r3,r4
CMP r3,r4
JMP[NE] @f64i_no
LA r4,0x000FFFFF
BOOL.8 r4,r2,r4
BOOL.14 r4,r4,r1
CMP r4,r0
JMP[NE] @f64i_no
MOVI r1,1
RET
f64i_no:
MOVI r1,0
RET

; f64_neg / f64_abs: flip/clear the binary64 sign bit
f64_neg:
LA r3,0x80000000
BOOL.6 r2,r2,r3
RET
f64_abs:
LA r3,0x7FFFFFFF
BOOL.8 r2,r2,r3
RET

; ---- binary64 integer conversions (phase 6b) ------------------------
.equ F64_ILO   0xF0A20
.equ F64_IHI   0xF0A21
.equ F64_ISIGN 0xF0A22
.equ F64_ISH   0xF0A23
.equ F64_IN    0xF0A24
.equ F64_RET   0xF0A25
.equ F64_RET2  0xF0A26

; 64-bit shifts: r1=lo,r2=hi,r3=count (0..63)
f64_shl1:
MOVI r3,1
JMP @f64_shl_n
f64_shr1:
MOVI r3,1
JMP @f64_shr_n
f64_shl_n:
ST r15,r14,0
ADD r14,r14,r13
CMP r3,r0
JMP[EQ] @f6l_d
f6l_l:
SHL r2,r2,1
SHR r6,r1,31
BOOL.14 r2,r2,r6
SHL r1,r1,1
SUB r3,r3,r13
CMP r3,r0
JMP[NE] @f6l_l
f6l_d:
SUB r14,r14,r13
LD r15,r14,0
RET
f64_shr_n:
ST r15,r14,0
ADD r14,r14,r13
CMP r3,r0
JMP[EQ] @f6r_d
f6r_l:
SHR r1,r1,1
MOVI r6,1
BOOL.8 r5,r2,r6
SHL r5,r5,31
BOOL.14 r1,r1,r5
SHR r2,r2,1
SUB r3,r3,r13
CMP r3,r0
JMP[NE] @f6r_l
f6r_d:
SUB r14,r14,r13
LD r15,r14,0
RET
f64_neg64:
ST r15,r14,0
ADD r14,r14,r13
CMP r1,r0
MOVI r5,0
MOVI[NE] r5,1
SUB r1,r0,r1
SUB r2,r0,r2
SUB r2,r2,r5
SUB r14,r14,r13
LD r15,r14,0
RET

; f64_u64_to_d: r1/r2 unsigned value, F64_ISIGN set -> binary64
f64_u64_to_d:
ST r15,r0,#F64_RET
ST r1,r0,#F64_ILO
ST r2,r0,#F64_IHI
CMP r2,r0
JMP[EQ] @f6u_lo
MOVI r6,63
LA r5,0x80000000
f6u_hi_l:
BOOL.8 r7,r2,r5
CMP r7,r0
JMP[NE] @f6u_have
SHR r5,r5,1
SUB r6,r6,r13
JMP @f6u_hi_l
f6u_lo:
LD r1,r0,#F64_ILO
CMP r1,r0
JMP[EQ] @f6u_zero
MOVI r6,31
LA r5,0x80000000
f6u_lo_l:
BOOL.8 r7,r1,r5
CMP r7,r0
JMP[NE] @f6u_have
SHR r5,r5,1
SUB r6,r6,r13
JMP @f6u_lo_l
f6u_have:
ST r6,r0,#F64_IN
LD r1,r0,#F64_ILO
LD r2,r0,#F64_IHI
MOVI r7,52
CMP r6,r7
JMP[GT] @f6u_shr
; n<=52: frac = a << (52-n)
SUB r3,r7,r6
ST r6,r0,#F64_ISH
CALL @f64_shl_n
LD r6,r0,#F64_ISH
JMP @f6u_pack
f6u_shr:
; sh = n-52; save n, keep original for guard/sticky
SUB r8,r6,r7
ST r8,r0,#F64_ISH
; round from the saved original while shifting it into frac
LD r1,r0,#F64_ILO
LD r2,r0,#F64_IHI
LD r8,r0,#F64_ISH
MOVI r9,0             ; guard
MOVI r10,0            ; sticky
MOVI r11,0            ; i
f6u_bl:
CMP r11,r8
JMP[GE] @f6u_bd
MOVI r7,1
BOOL.8 r7,r1,r7
ADDI r6,r8,-1
CMP r11,r6
JMP[NE] @f6u_st
ADD r9,r7,r0
JMP @f6u_bn
f6u_st:
BOOL.14 r10,r10,r7
f6u_bn:
CALL @f64_shr1
ADD r11,r11,r13
JMP @f6u_bl
f6u_bd:
; keep only the low 52 fraction bits; the exponent carries the implicit one
LA r7,0x000FFFFF
BOOL.8 r2,r2,r7
; r1/r2 currently original >> sh = frac
CMP r9,r0
JMP[EQ] @f6u_pack
CMP r10,r0
JMP[NE] @f6u_rup
MOVI r7,1
BOOL.8 r7,r1,r7
CMP r7,r0
JMP[EQ] @f6u_pack
f6u_rup:
ADD r1,r1,r13
CMP r1,r0
JMP[NE] @f6u_rchk
ADD r2,r2,r13
f6u_rchk:
LA r6,0x00100000
BOOL.8 r7,r2,r6
CMP r7,r0
JMP[EQ] @f6u_pack
MOVI r1,0
MOVI r2,0
LD r7,r0,#F64_IN
ADD r7,r7,r13
ST r7,r0,#F64_IN
f6u_pack:
; r1/r2=frac; n was preserved at f6u_have
LD r6,r0,#F64_IN
; high = (n+1023)<<20 | (frac_hi & 0xFFFFF) | sign<<31
ADDI r6,r6,1023
SHL r6,r6,20
LA r7,0x000FFFFF
BOOL.8 r8,r2,r7
BOOL.14 r6,r6,r8
LD r7,r0,#F64_ISIGN
SHL r7,r7,31
BOOL.14 r6,r6,r7
MOVI r2,0
ADD r2,r6,r0
; low = frac low already in r1
LD r15,r0,#F64_RET
RET
f6u_zero:
ST r0,r0,#F64_ISIGN
MOVI r1,0
MOVI r2,0
LD r15,r0,#F64_RET
RET

; f64_ll2d / f64_ull2d: r1=lo,r2=hi -> binary64
f64_ull2d:
ST r0,r0,#F64_ISIGN
JMP @f64_u64_to_d
f64_ll2d:
ST r15,r0,#F64_RET
ST r1,r0,#F64_ILO
ST r2,r0,#F64_IHI
SHR r3,r2,31
ST r3,r0,#F64_ISIGN
CMP r3,r0
JMP[EQ] @f6ll_pos
LD r1,r0,#F64_ILO
LD r2,r0,#F64_IHI
CALL @f64_neg64
LD r15,r0,#F64_RET
JMP @f64_u64_to_d
f6ll_pos:
LD r1,r0,#F64_ILO
LD r2,r0,#F64_IHI
LD r15,r0,#F64_RET
JMP @f64_u64_to_d

; f64_d2ll: r1=lo,r2=hi -> r1/r2 signed 64-bit (truncate)
f64_d2ll:
ST r15,r0,#F64_RET
ST r1,r0,#F64_ILO
ST r2,r0,#F64_IHI
SHR r3,r2,31
ST r3,r0,#F64_ISIGN
SHR r4,r2,20
MOVI r5,0x7FF
BOOL.8 r4,r4,r5
CMP r4,r0
JMP[EQ] @f6d_zero
CMP r4,r5
JMP[EQ] @f6d_zero
LA r5,0x000FFFFF
BOOL.8 r5,r2,r5
LA r6,0x00100000
BOOL.14 r5,r5,r6
ST r5,r0,#F64_IHI
LD r5,r0,#F64_ILO
ST r5,r0,#F64_ILO
ADDI r4,r4,-1075
ST r4,r0,#F64_ISH
CMPS r4,r0
JMP[LT] @f6d_right
MOVI r6,64
CMP r4,r6
JMP[GE] @f6d_ovf
LD r1,r0,#F64_ILO
LD r2,r0,#F64_IHI
ADD r3,r4,r0
CALL @f64_shl_n
JMP @f6d_sign
f6d_right:
SUB r3,r0,r4
MOVI r6,64
CMP r3,r6
JMP[GE] @f6d_zero
LD r1,r0,#F64_ILO
LD r2,r0,#F64_IHI
CALL @f64_shr_n
JMP @f6d_sign
f6d_ovf:
LD r1,r0,#F64_ISIGN
CMP r1,r0
JMP[EQ] @f6d_zero
LA r1,0
LA r2,0x80000000
LD r15,r0,#F64_RET
RET
f6d_sign:
LD r5,r0,#F64_ISIGN
CMP r5,r0
JMP[EQ] @f6d_ret
CALL @f64_neg64
f6d_ret:
LD r15,r0,#F64_RET
RET
f6d_zero:
MOVI r1,0
MOVI r2,0
LD r15,r0,#F64_RET
RET

; 32-bit wrappers
f64_i2d:
ST r15,r0,#F64_RET
ST r1,r0,#F64_ILO
SHR r3,r1,31
ST r3,r0,#F64_ISIGN
CMP r3,r0
JMP[EQ] @f6i_pos
LA r2,0xFFFFFFFF
ST r2,r0,#F64_IHI
LD r1,r0,#F64_ILO
CALL @f64_neg64
LD r15,r0,#F64_RET
JMP @f64_u64_to_d
f6i_pos:
MOVI r2,0
ST r2,r0,#F64_IHI
LD r1,r0,#F64_ILO
LD r15,r0,#F64_RET
JMP @f64_u64_to_d
f64_u2d:
ST r0,r0,#F64_ISIGN
MOVI r2,0
JMP @f64_u64_to_d
f64_d2i:
ST r15,r0,#F64_RET2
CALL @f64_d2ll
LD r15,r0,#F64_RET2
RET

; ---- binary64 add/sub (phase 6c) ------------------------------------
.equ F64_ALO 0xF0A00
.equ F64_AHI 0xF0A01
.equ F64_BLO 0xF0A02
.equ F64_BHI 0xF0A03
.equ F64_MLO 0xF0A04
.equ F64_MHI 0xF0A05
.equ F64_NLO 0xF0A06
.equ F64_NHI 0xF0A07
.equ F64_SA  0xF0A08
.equ F64_SB  0xF0A09
.equ F64_EA  0xF0A0A
.equ F64_EB  0xF0A0B
.equ F64_E   0xF0A0C
.equ F64_STK 0xF0A0D
.equ F64_TMP 0xF0A0E
.equ F64_REM 0xF0A0F
.equ F64P_RET 0xF0A4F

; leaf 64-bit helpers; callers restore their own r15
f64_add64:
ADD r1,r1,r3
CMP r1,r3
MOVI r5,0
MOVI[LT] r5,1
ADD r2,r2,r4
ADD r2,r2,r5
RET
f64_sub64:
CMP r1,r3
MOVI r5,0
MOVI[LT] r5,1
SUB r1,r1,r3
SUB r2,r2,r4
SUB r2,r2,r5
RET
f64_cmp64:
CMP r2,r4
JMP[LT] @fc64_lt
JMP[GT] @fc64_gt
CMP r1,r3
JMP[LT] @fc64_lt
JMP[GT] @fc64_gt
MOVI r1,0
RET
fc64_lt:
LA r1,0xFFFFFFFF
RET
fc64_gt:
MOVI r1,1
RET

; pack: F64_SA sign, F64_E exponent, F64_MHI:F64_MLO mantissa.
f64_pack:
LD r1,r0,#F64_MLO
MOVI r2,7
BOOL.8 r3,r1,r2
ST r3,r0,#F64_REM
SHR r4,r1,3
LD r2,r0,#F64_MHI
SHL r5,r2,29
BOOL.14 r4,r4,r5
SHR r5,r2,3
; round to nearest even from the low three bits
LD r3,r0,#F64_REM
MOVI r6,4
CMP r3,r6
JMP[GT] @fpk_round
JMP[LT] @fpk_carry
MOVI r6,1
BOOL.8 r6,r4,r6
CMP r6,r0
JMP[EQ] @fpk_carry
fpk_round:
ADD r4,r4,r13
CMP r4,r0
JMP[NE] @fpk_carry
ADD r5,r5,r13
fpk_carry:
; if bit53 set, shift right and bump exponent
LA r6,0x00200000
BOOL.8 r7,r5,r6
CMP r7,r0
JMP[EQ] @fpk_exp
MOVI r7,1
BOOL.8 r7,r4,r7
MOVI r8,1
BOOL.8 r8,r5,r8
SHL r8,r8,31
SHR r4,r4,1
SHR r6,r5,1
BOOL.14 r4,r4,r8
ADD r5,r6,r0
BOOL.14 r4,r4,r7
LD r6,r0,#F64_E
ADD r6,r6,r13
ST r6,r0,#F64_E
; carry rounded the 53-bit mantissa up: rebuild the 56-bit form used by
; the subnormal path so it does not shift the pre-carry value again.
SHL r6,r4,3
SHR r7,r4,29
SHL r8,r5,3
BOOL.14 r8,r8,r7
ST r6,r0,#F64_MLO
ST r8,r0,#F64_MHI
fpk_exp:
LD r6,r0,#F64_E
; Check the signed underflow before the unsigned inf compare: a negative
; exponent is a huge unsigned value and would otherwise look like inf.
CMPS r6,r0
JMP[LE] @fpk_sub
MOVI r7,0x7FF
CMP r6,r7
JMP[GE] @fpk_inf
SHL r6,r6,20
LA r7,0x000FFFFF
BOOL.8 r5,r5,r7
BOOL.14 r6,r6,r5
LD r7,r0,#F64_SA
SHL r7,r7,31
BOOL.14 r6,r6,r7
ADD r2,r6,r0
ADD r1,r4,r0
RET
fpk_inf:
LD r6,r0,#F64_SA
SHL r6,r6,31
LA r7,0x7FF00000
BOOL.14 r2,r6,r7
MOVI r1,0
RET
fpk_sub:
; e <= 0: round into the subnormal range (C sf_pack branch).
ST r15,r0,#F64P_RET
LD r6,r0,#F64_E
MOVI r7,1
SUB r6,r7,r6          ; sh = 1 - e
MOVI r7,53
CMP r6,r7
JMP[GT] @fpk_sub_zero
ADD r10,r6,r0         ; save sh (f64_shl_n/shr_n clobber r6)
; sticky = any of the sh low bits of m
LD r1,r0,#F64_MLO
LD r2,r0,#F64_MHI
MOVI r7,64
SUB r3,r7,r10
CALL @f64_shl_n
BOOL.14 r8,r1,r2
MOVI r9,0
CMP r8,r0
JMP[EQ] @fpk_sub_stk0
MOVI r9,1
fpk_sub_stk0:
; t = m >> sh
LD r1,r0,#F64_MLO
LD r2,r0,#F64_MHI
ADD r3,r10,r0
CALL @f64_shr_n
SHR r4,r1,3           ; mant low = t >> 3
SHL r5,r2,29
BOOL.14 r4,r4,r5
SHR r5,r2,3           ; mant high
MOVI r6,7
BOOL.8 r6,r1,r6       ; rem = t & 7
MOVI r7,4
CMP r6,r7
JMP[GT] @fpk_sub_round
JMP[LT] @fpk_sub_pack
; tie: round up if any discarded bit remains or mant is odd
CMP r9,r0
JMP[NE] @fpk_sub_round
MOVI r7,1
BOOL.8 r7,r4,r7
CMP r7,r0
JMP[EQ] @fpk_sub_pack
fpk_sub_round:
ADD r4,r4,r13
CMP r4,r0
JMP[NE] @fpk_sub_pack
ADD r5,r5,r13
fpk_sub_pack:
LD r6,r0,#F64_SA
SHL r6,r6,31
LA r7,0x00100000
BOOL.8 r8,r5,r7
CMP r8,r0
JMP[NE] @fpk_sub_norm
; subnormal: exponent 0, fraction = mant
LA r7,0x000FFFFF
BOOL.8 r5,r5,r7
BOOL.14 r2,r6,r5
ADD r1,r4,r0
LD r15,r0,#F64P_RET
RET
fpk_sub_norm:
; rounding carried into bit 52: smallest normal, exponent 1
LA r7,0x000FFFFF
BOOL.8 r5,r5,r7
LA r7,0x00100000
BOOL.14 r5,r5,r7
BOOL.14 r2,r6,r5
ADD r1,r4,r0
LD r15,r0,#F64P_RET
RET
fpk_sub_zero:
LD r6,r0,#F64_SA
SHL r6,r6,31
ADD r2,r6,r0
MOVI r1,0
LD r15,r0,#F64P_RET
RET

fpk_zero:
LD r6,r0,#F64_SA
SHL r6,r6,31
ADD r2,r6,r0
MOVI r1,0
RET

; f64_sub: flip b's sign and reuse add
f64_sub:
LA r5,0x80000000
BOOL.6 r4,r4,r5
JMP @f64_add

; f64_add: r1/r2 + r3/r4 -> r1/r2
f64_add:
ST r15,r0,#F64_RET
ST r1,r0,#F64_ALO
ST r2,r0,#F64_AHI
ST r3,r0,#F64_BLO
ST r4,r0,#F64_BHI
SHR r5,r2,20
MOVI r6,0x7FF
BOOL.8 r5,r5,r6
ST r5,r0,#F64_EA
SHR r5,r4,20
BOOL.8 r5,r5,r6
ST r5,r0,#F64_EB
SHR r5,r2,31
ST r5,r0,#F64_SA
SHR r5,r4,31
ST r5,r0,#F64_SB
LD r5,r0,#F64_EA
MOVI r6,0x7FF
CMP r5,r6
JMP[EQ] @fa_special_a
LD r5,r0,#F64_EB
CMP r5,r6
JMP[EQ] @fa_special_b
; unpack a
LD r5,r0,#F64_AHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
LD r7,r0,#F64_ALO
BOOL.14 r6,r5,r7
LD r5,r0,#F64_EA
CMP r5,r0
JMP[NE] @fa_a_norm
CMP r6,r0
JMP[NE] @fa_a_sub
; a is zero; if b is zero too, +0 + -0 is +0
LD r5,r0,#F64_EB
CMP r5,r0
JMP[NE] @fa_ret_b
LD r5,r0,#F64_BHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
LD r7,r0,#F64_BLO
BOOL.14 r5,r5,r7
CMP r5,r0
JMP[NE] @fa_ret_b
LD r5,r0,#F64_SA
LD r6,r0,#F64_SB
BOOL.8 r5,r5,r6
SHL r5,r5,31
MOVI r1,0
ADD r2,r5,r0
JMP @fa_done
fa_a_sub:
ST r7,r0,#F64_MLO
ST r5,r0,#F64_MHI
MOVI r5,1
ST r5,r0,#F64_EA
JMP @fa_unpack_b
fa_a_norm:
LD r5,r0,#F64_AHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
LA r6,0x00100000
BOOL.14 r5,r5,r6
ST r5,r0,#F64_MHI
LD r5,r0,#F64_ALO
ST r5,r0,#F64_MLO
fa_unpack_b:
LD r5,r0,#F64_BHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
LD r7,r0,#F64_BLO
BOOL.14 r6,r5,r7
LD r5,r0,#F64_EB
CMP r5,r0
JMP[NE] @fa_b_norm
CMP r6,r0
JMP[EQ] @fa_ret_a
ST r7,r0,#F64_NLO
ST r5,r0,#F64_NHI
MOVI r5,1
ST r5,r0,#F64_EB
JMP @fa_order
fa_b_norm:
LD r5,r0,#F64_BHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
LA r6,0x00100000
BOOL.14 r5,r5,r6
ST r5,r0,#F64_NHI
LD r5,r0,#F64_BLO
ST r5,r0,#F64_NLO
fa_order:
LD r1,r0,#F64_EA
LD r2,r0,#F64_EB
CMP r1,r2
JMP[GE] @fa_ordered
LD r3,r0,#F64_MLO
LD r4,r0,#F64_MHI
LD r5,r0,#F64_NLO
LD r6,r0,#F64_NHI
ST r5,r0,#F64_MLO
ST r6,r0,#F64_MHI
ST r3,r0,#F64_NLO
ST r4,r0,#F64_NHI
ST r2,r0,#F64_EA
ST r1,r0,#F64_EB
LD r3,r0,#F64_SA
LD r4,r0,#F64_SB
ST r4,r0,#F64_SA
ST r3,r0,#F64_SB
fa_ordered:
; Shift both mantissas left by three first so the alignment right-shift keeps
; guard bits (instead of collapsing them into a single sticky bit).
LD r1,r0,#F64_MLO
LD r2,r0,#F64_MHI
MOVI r3,3
CALL @f64_shl_n
ST r1,r0,#F64_MLO
ST r2,r0,#F64_MHI
LD r1,r0,#F64_NLO
LD r2,r0,#F64_NHI
MOVI r3,3
CALL @f64_shl_n
ST r1,r0,#F64_NLO
ST r2,r0,#F64_NHI
; d = ea - eb
LD r1,r0,#F64_EA
LD r2,r0,#F64_EB
SUB r1,r1,r2
ST r1,r0,#F64_TMP
ST r0,r0,#F64_STK
MOVI r2,64
CMP r1,r2
JMP[LT] @fa_shrink
; d>=64: all N bits are sticky
LD r3,r0,#F64_NLO
LD r4,r0,#F64_NHI
BOOL.14 r5,r3,r4
ST r5,r0,#F64_STK
ST r0,r0,#F64_NLO
ST r0,r0,#F64_NHI
JMP @fa_align_done
fa_shrink:
LD r3,r0,#F64_TMP
CMP r3,r0
JMP[EQ] @fa_align_done
LD r1,r0,#F64_NLO
LD r2,r0,#F64_NHI
LD r8,r0,#F64_STK
LD r9,r0,#F64_TMP
fa_shl_loop:
CMP r9,r0
JMP[EQ] @fa_shl_done
MOVI r6,1
BOOL.8 r5,r1,r6
BOOL.14 r8,r8,r5
SHR r1,r1,1
MOVI r6,1
BOOL.8 r5,r2,r6
SHL r5,r5,31
BOOL.14 r1,r1,r5
SHR r2,r2,1
SUB r9,r9,r13
JMP @fa_shl_loop
fa_shl_done:
ST r1,r0,#F64_NLO
ST r2,r0,#F64_NHI
ST r8,r0,#F64_STK
fa_align_done:
LD r5,r0,#F64_STK
LD r1,r0,#F64_NLO
BOOL.14 r1,r1,r5
ST r1,r0,#F64_NLO
fa_scale:
LD r5,r0,#F64_SA
LD r6,r0,#F64_SB
CMP r5,r6
JMP[NE] @fa_diff
; same sign: m = ma + mb
LD r1,r0,#F64_MLO
LD r2,r0,#F64_MHI
LD r3,r0,#F64_NLO
LD r4,r0,#F64_NHI
CALL @f64_add64
ST r1,r0,#F64_MLO
ST r2,r0,#F64_MHI
LD r6,r0,#F64_EA
ST r6,r0,#F64_E
LA r6,0x01000000
BOOL.8 r7,r2,r6
CMP r7,r0
JMP[EQ] @fa_pack
; m = (m >> 1) | (m & 1); e++
MOVI r7,1
BOOL.8 r7,r1,r7
MOVI r8,1
BOOL.8 r8,r2,r8
SHL r8,r8,31
SHR r1,r1,1
SHR r2,r2,1
BOOL.14 r1,r1,r8
BOOL.14 r1,r1,r7
ST r1,r0,#F64_MLO
ST r2,r0,#F64_MHI
LD r6,r0,#F64_E
ADD r6,r6,r13
ST r6,r0,#F64_E
JMP @fa_pack
fa_diff:
LD r1,r0,#F64_MLO
LD r2,r0,#F64_MHI
LD r3,r0,#F64_NLO
LD r4,r0,#F64_NHI
CALL @f64_cmp64
CMPS r1,r0
JMP[LT] @fa_diff_n
; ma >= mb
LD r1,r0,#F64_MLO
LD r2,r0,#F64_MHI
LD r3,r0,#F64_NLO
LD r4,r0,#F64_NHI
CALL @f64_sub64
LD r6,r0,#F64_EA
JMP @fa_diff_have
fa_diff_n:
LD r1,r0,#F64_NLO
LD r2,r0,#F64_NHI
LD r3,r0,#F64_MLO
LD r4,r0,#F64_MHI
CALL @f64_sub64
LD r6,r0,#F64_EB
LD r7,r0,#F64_SB
ST r7,r0,#F64_SA
fa_diff_have:
ST r6,r0,#F64_E
BOOL.14 r7,r1,r2
CMP r7,r0
JMP[EQ] @fa_zero
; normalize until bit 55 is set
fa_norm:
LA r6,0x00800000
BOOL.8 r7,r2,r6
CMP r7,r0
JMP[NE] @fa_norm_d
MOVI r3,1
CALL @f64_shl_n
LD r6,r0,#F64_E
SUB r6,r6,r13
ST r6,r0,#F64_E
JMP @fa_norm
fa_norm_d:
ST r1,r0,#F64_MLO
ST r2,r0,#F64_MHI
fa_pack:
LD r1,r0,#F64_MLO
ST r1,r0,#F64_MLO
LD r1,r0,#F64_MHI
ST r1,r0,#F64_MHI
LD r1,r0,#F64_SA
ST r1,r0,#F64_SA
LD r1,r0,#F64_E
ST r1,r0,#F64_E
CALL @f64_pack
JMP @fa_done

fa_special_a:
; frac(a)
LD r5,r0,#F64_AHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
LD r7,r0,#F64_ALO
BOOL.14 r5,r5,r7
CMP r5,r0
JMP[EQ] @fa_a_inf
; quiet a
LD r5,r0,#F64_AHI
LA r6,0x00080000
BOOL.14 r5,r5,r6
ST r5,r0,#F64_AHI
JMP @fa_ret_a
fa_a_inf:
LD r5,r0,#F64_EB
MOVI r6,0x7FF
CMP r5,r6
JMP[NE] @fa_ret_a
LD r5,r0,#F64_BHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
LD r7,r0,#F64_BLO
BOOL.14 r5,r5,r7
CMP r5,r0
JMP[NE] @fa_qnan_b
LD r5,r0,#F64_SA
LD r6,r0,#F64_SB
CMP r5,r6
JMP[NE] @fa_qnan
JMP @fa_ret_a
fa_special_b:
LD r5,r0,#F64_BHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
LD r7,r0,#F64_BLO
BOOL.14 r5,r5,r7
CMP r5,r0
JMP[EQ] @fa_ret_b
; quiet b
LD r5,r0,#F64_BHI
LA r6,0x00080000
BOOL.14 r5,r5,r6
ST r5,r0,#F64_BHI
JMP @fa_ret_b
fa_qnan_b:
LD r5,r0,#F64_BHI
LA r6,0x00080000
BOOL.14 r5,r5,r6
ST r5,r0,#F64_BHI
JMP @fa_ret_b
fa_qnan:
MOVI r1,0
LA r2,0x7FF80000
JMP @fa_done
fa_zero:
MOVI r1,0
MOVI r2,0
JMP @fa_done
fa_ret_a:
LD r1,r0,#F64_ALO
LD r2,r0,#F64_AHI
JMP @fa_done
fa_ret_b:
LD r1,r0,#F64_BLO
LD r2,r0,#F64_BHI
fa_done:
LD r15,r0,#F64_RET
RET

; ---- binary64 multiply (phase 6d) -----------------------------------
; 128-bit product of the two 53-bit significands, normalized to 56 bits
; (implicit one + 52 fraction + 3 guard bits) and rounded by f64_pack.
.equ F64M_RET 0xF0A30
.equ F64M_EA   0xF0A31
.equ F64M_EB   0xF0A32
.equ F64M_SA   0xF0A33
.equ F64M_SB   0xF0A34
.equ F64M_SIGN 0xF0A35
.equ F64M_MA0  0xF0A36
.equ F64M_MA1  0xF0A37
.equ F64M_MB0  0xF0A38
.equ F64M_MB1  0xF0A39
.equ F64M_A0   0xF0A3A
.equ F64M_A1   0xF0A3B
.equ F64M_A2   0xF0A3C
.equ F64M_A3   0xF0A3D
.equ F64M_P0L  0xF0A3E
.equ F64M_P0H  0xF0A3F
.equ F64M_P1L  0xF0A40
.equ F64M_P1H  0xF0A41
.equ F64M_P2L  0xF0A42
.equ F64M_P2H  0xF0A43
.equ F64M_P3L  0xF0A44
.equ F64M_P3H  0xF0A45
.equ F64M_MSB  0xF0A46
.equ F64M_STK  0xF0A47
.equ F64M_E    0xF0A48
.equ F64M_C1   0xF0A49
.equ F64M_C2   0xF0A4A
.equ F64M_FA0  0xF0A4B
.equ F64M_FA1  0xF0A4C
.equ F64M_FB0  0xF0A4D
.equ F64M_FB1  0xF0A4E

; f64_add32c: r1 = r1 + r2, r3 = carry (0/1).  Leaf.
f64_add32c:
ADD r1,r1,r2
CMP r1,r2
MOVI r3,0
MOVI[LT] r3,1
RET

; f64_hi32: r1 nonzero -> r1 = index of highest set bit.  Leaf.
f64_hi32:
MOVI r3,31
LA r4,0x80000000
f64_hi32_l:
BOOL.8 r5,r1,r4
CMP r5,r0
JMP[NE] @f64_hi32_d
SHR r4,r4,1
SUB r3,r3,r13
JMP @f64_hi32_l
f64_hi32_d:
ADD r1,r3,r0
RET

; f64_mul: r1/r2 * r3/r4 -> r1/r2
f64_mul:
ST r15,r0,#F64M_RET
ST r1,r0,#F64_ALO
ST r2,r0,#F64_AHI
ST r3,r0,#F64_BLO
ST r4,r0,#F64_BHI
; signs
SHR r5,r2,31
ST r5,r0,#F64M_SA
SHR r5,r4,31
ST r5,r0,#F64M_SB
LD r5,r0,#F64M_SA
LD r6,r0,#F64M_SB
BOOL.6 r7,r5,r6
ST r7,r0,#F64M_SIGN
; exponents
SHR r5,r2,20
MOVI r6,0x7FF
BOOL.8 r5,r5,r6
ST r5,r0,#F64M_EA
SHR r5,r4,20
BOOL.8 r5,r5,r6
ST r5,r0,#F64M_EB
; fractions
LD r5,r0,#F64_AHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
ST r5,r0,#F64M_FA1
LD r5,r0,#F64_ALO
ST r5,r0,#F64M_FA0
LD r5,r0,#F64_BHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
ST r5,r0,#F64M_FB1
LD r5,r0,#F64_BLO
ST r5,r0,#F64M_FB0
; NaN?
LD r6,r0,#F64M_EA
MOVI r7,0x7FF
CMP r6,r7
JMP[NE] @fm_nan_b
LD r5,r0,#F64M_FA1
LD r8,r0,#F64M_FA0
BOOL.14 r5,r5,r8
CMP r5,r0
JMP[NE] @fm_nan
fm_nan_b:
LD r6,r0,#F64M_EB
CMP r6,r7
JMP[NE] @fm_finite
LD r5,r0,#F64M_FB1
LD r8,r0,#F64M_FB0
BOOL.14 r5,r5,r8
CMP r5,r0
JMP[NE] @fm_nan
fm_finite:
; infinities and zeros
LD r6,r0,#F64M_EA
MOVI r7,0x7FF
CMP r6,r7
JMP[EQ] @fm_a_inf
LD r6,r0,#F64M_EB
CMP r6,r7
JMP[EQ] @fm_b_inf
JMP @fm_zero_chk
fm_a_inf:
; inf * 0 is NaN
LD r6,r0,#F64M_EB
CMP r6,r0
JMP[NE] @fm_inf
LD r5,r0,#F64M_FB1
LD r8,r0,#F64M_FB0
BOOL.14 r5,r5,r8
CMP r5,r0
JMP[EQ] @fm_nan
JMP @fm_inf
fm_b_inf:
; 0 * inf is NaN
LD r6,r0,#F64M_EA
CMP r6,r0
JMP[NE] @fm_inf
LD r5,r0,#F64M_FA1
LD r8,r0,#F64M_FA0
BOOL.14 r5,r5,r8
CMP r5,r0
JMP[EQ] @fm_nan
JMP @fm_inf
fm_zero_chk:
; a == 0 or b == 0 -> signed zero
LD r6,r0,#F64M_EA
CMP r6,r0
JMP[NE] @fm_zero_b
LD r5,r0,#F64M_FA1
LD r8,r0,#F64M_FA0
BOOL.14 r5,r5,r8
CMP r5,r0
JMP[EQ] @fm_zero
fm_zero_b:
LD r6,r0,#F64M_EB
CMP r6,r0
JMP[NE] @fm_unpack
LD r5,r0,#F64M_FB1
LD r8,r0,#F64M_FB0
BOOL.14 r5,r5,r8
CMP r5,r0
JMP[EQ] @fm_zero
fm_unpack:
; ma
LD r5,r0,#F64M_FA1
LD r6,r0,#F64M_EA
CMP r6,r0
JMP[EQ] @fm_a_sub
LA r7,0x00100000
BOOL.14 r5,r5,r7
JMP @fm_a_done
fm_a_sub:
MOVI r6,1
ST r6,r0,#F64M_EA
fm_a_done:
ST r5,r0,#F64M_MA1
LD r5,r0,#F64M_FA0
ST r5,r0,#F64M_MA0
; mb
LD r5,r0,#F64M_FB1
LD r6,r0,#F64M_EB
CMP r6,r0
JMP[EQ] @fm_b_sub
LA r7,0x00100000
BOOL.14 r5,r5,r7
JMP @fm_b_done
fm_b_sub:
MOVI r6,1
ST r6,r0,#F64M_EB
fm_b_done:
ST r5,r0,#F64M_MB1
LD r5,r0,#F64M_FB0
ST r5,r0,#F64M_MB0
; four 32x32 -> 64 partial products
LD r7,r0,#F64M_MA0
LD r8,r0,#F64M_MA1
LD r9,r0,#F64M_MB0
LD r10,r0,#F64M_MB1
MUL r11,r7,r9
MULHU r12,r7,r9
ST r11,r0,#F64M_P0L
ST r12,r0,#F64M_P0H
MUL r11,r7,r10
MULHU r12,r7,r10
ST r11,r0,#F64M_P1L
ST r12,r0,#F64M_P1H
MUL r11,r8,r9
MULHU r12,r8,r9
ST r11,r0,#F64M_P2L
ST r12,r0,#F64M_P2H
MUL r11,r8,r10
MULHU r12,r8,r10
ST r11,r0,#F64M_P3L
ST r12,r0,#F64M_P3H
; a0 = p0l
LD r1,r0,#F64M_P0L
ST r1,r0,#F64M_A0
; a1 = p0h + p1l + p2l
LD r1,r0,#F64M_P0H
LD r2,r0,#F64M_P1L
CALL @f64_add32c
ST r3,r0,#F64M_C1
LD r2,r0,#F64M_P2L
CALL @f64_add32c
LD r4,r0,#F64M_C1
ADD r4,r4,r3
ST r4,r0,#F64M_C1
ST r1,r0,#F64M_A1
; a2 = p3l + p1h + p2h
LD r1,r0,#F64M_P3L
LD r2,r0,#F64M_P1H
CALL @f64_add32c
ST r3,r0,#F64M_C2
LD r2,r0,#F64M_P2H
CALL @f64_add32c
LD r4,r0,#F64M_C2
ADD r4,r4,r3
ST r4,r0,#F64M_C2
; + carry1 from the a1 sum
LD r2,r0,#F64M_C1
CALL @f64_add32c
LD r4,r0,#F64M_C2
ADD r4,r4,r3
ST r4,r0,#F64M_C2
ST r1,r0,#F64M_A2
; a3 = p3h + carry2
LD r1,r0,#F64M_P3H
LD r2,r0,#F64M_C2
ADD r1,r1,r2
ST r1,r0,#F64M_A3
; msb
LD r1,r0,#F64M_A3
CMP r1,r0
JMP[EQ] @fm_msb2
CALL @f64_hi32
ADDI r1,r1,96
JMP @fm_msb_done
fm_msb2:
LD r1,r0,#F64M_A2
CMP r1,r0
JMP[EQ] @fm_msb1
CALL @f64_hi32
ADDI r1,r1,64
JMP @fm_msb_done
fm_msb1:
LD r1,r0,#F64M_A1
CMP r1,r0
JMP[EQ] @fm_msb0
CALL @f64_hi32
ADDI r1,r1,32
JMP @fm_msb_done
fm_msb0:
LD r1,r0,#F64M_A0
CALL @f64_hi32
fm_msb_done:
ST r1,r0,#F64M_MSB
; e = ea + eb - 1023 + msb - 104
LD r2,r0,#F64M_EA
LD r3,r0,#F64M_EB
ADD r2,r2,r3
ADDI r2,r2,-1023
ADD r2,r2,r1
ADDI r2,r2,-104
ST r2,r0,#F64M_E
; normalize to msb = 55; left shifts must start with a clear sticky bit
ST r0,r0,#F64M_STK
fm_norm_l:
LD r1,r0,#F64M_MSB
MOVI r2,55
CMP r1,r2
JMP[GE] @fm_norm_r
; left shift 128 by one
LD r1,r0,#F64M_A0
SHR r6,r1,31
SHL r1,r1,1
ST r1,r0,#F64M_A0
LD r1,r0,#F64M_A1
SHR r7,r1,31
SHL r1,r1,1
BOOL.14 r1,r1,r6
ST r1,r0,#F64M_A1
LD r1,r0,#F64M_A2
SHR r6,r1,31
SHL r1,r1,1
BOOL.14 r1,r1,r7
ST r1,r0,#F64M_A2
LD r1,r0,#F64M_A3
SHL r1,r1,1
BOOL.14 r1,r1,r6
ST r1,r0,#F64M_A3
LD r1,r0,#F64M_MSB
ADD r1,r1,r13
ST r1,r0,#F64M_MSB
JMP @fm_norm_l
fm_norm_r:
LD r1,r0,#F64M_MSB
MOVI r2,55
CMP r1,r2
JMP[LE] @fm_norm_done
; sticky |= a0 & 1; right shift 128 by one
LD r1,r0,#F64M_A0
MOVI r2,1
BOOL.8 r3,r1,r2
LD r4,r0,#F64M_STK
BOOL.14 r4,r4,r3
ST r4,r0,#F64M_STK
SHR r1,r1,1
LD r2,r0,#F64M_A1
SHL r3,r2,31
BOOL.14 r1,r1,r3
ST r1,r0,#F64M_A0
SHR r2,r2,1
LD r3,r0,#F64M_A2
SHL r4,r3,31
BOOL.14 r2,r2,r4
ST r2,r0,#F64M_A1
SHR r3,r3,1
LD r4,r0,#F64M_A3
SHL r5,r4,31
BOOL.14 r3,r3,r5
ST r3,r0,#F64M_A2
SHR r4,r4,1
ST r4,r0,#F64M_A3
LD r1,r0,#F64M_MSB
SUB r1,r1,r13
ST r1,r0,#F64M_MSB
JMP @fm_norm_r
fm_norm_done:
; sticky -> low bit
LD r1,r0,#F64M_STK
CMP r1,r0
JMP[EQ] @fm_pack
LD r1,r0,#F64M_A0
MOVI r2,1
BOOL.14 r1,r1,r2
ST r1,r0,#F64M_A0
fm_pack:
LD r1,r0,#F64M_A0
ST r1,r0,#F64_MLO
LD r1,r0,#F64M_A1
LA r2,0x00FFFFFF
BOOL.8 r1,r1,r2
ST r1,r0,#F64_MHI
LD r1,r0,#F64M_E
ST r1,r0,#F64_E
LD r1,r0,#F64M_SIGN
ST r1,r0,#F64_SA
CALL @f64_pack
JMP @fm_done
fm_inf:
LD r5,r0,#F64M_SIGN
SHL r5,r5,31
LA r6,0x7FF00000
BOOL.14 r2,r5,r6
MOVI r1,0
JMP @fm_done
fm_zero:
LD r5,r0,#F64M_SIGN
SHL r5,r5,31
ADD r2,r5,r0
MOVI r1,0
JMP @fm_done
fm_nan:
MOVI r1,0
LA r2,0x7FF80000
fm_done:
LD r15,r0,#F64M_RET
RET

; ---- binary64 divide (phase 6d) -------------------------------------
; Restoring long division of the two 53-bit significands: 56 quotient bits
; plus a sticky bit, then f64_pack rounds the result.
.equ F64D_RET 0xF0A60
.equ F64D_EA   0xF0A61
.equ F64D_EB   0xF0A62
.equ F64D_SA   0xF0A63
.equ F64D_SB   0xF0A64
.equ F64D_SIGN 0xF0A65
.equ F64D_MA0  0xF0A66
.equ F64D_MA1  0xF0A67
.equ F64D_MB0  0xF0A68
.equ F64D_MB1  0xF0A69
.equ F64D_Q0   0xF0A6A
.equ F64D_Q1   0xF0A6B
.equ F64D_R0   0xF0A6C
.equ F64D_R1   0xF0A6D
.equ F64D_I    0xF0A6E
.equ F64D_E    0xF0A6F
.equ F64D_FA0  0xF0A70
.equ F64D_FA1  0xF0A71
.equ F64D_FB0  0xF0A72
.equ F64D_FB1  0xF0A73

f64_div:
ST r15,r0,#F64D_RET
ST r1,r0,#F64_ALO
ST r2,r0,#F64_AHI
ST r3,r0,#F64_BLO
ST r4,r0,#F64_BHI
; signs
SHR r5,r2,31
ST r5,r0,#F64D_SA
SHR r5,r4,31
ST r5,r0,#F64D_SB
LD r5,r0,#F64D_SA
LD r6,r0,#F64D_SB
BOOL.6 r7,r5,r6
ST r7,r0,#F64D_SIGN
; exponents
SHR r5,r2,20
MOVI r6,0x7FF
BOOL.8 r5,r5,r6
ST r5,r0,#F64D_EA
SHR r5,r4,20
BOOL.8 r5,r5,r6
ST r5,r0,#F64D_EB
; fractions
LD r5,r0,#F64_AHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
ST r5,r0,#F64D_FA1
LD r5,r0,#F64_ALO
ST r5,r0,#F64D_FA0
LD r5,r0,#F64_BHI
LA r6,0x000FFFFF
BOOL.8 r5,r5,r6
ST r5,r0,#F64D_FB1
LD r5,r0,#F64_BLO
ST r5,r0,#F64D_FB0
; NaN?
LD r6,r0,#F64D_EA
MOVI r7,0x7FF
CMP r6,r7
JMP[NE] @fd_nan_b
LD r5,r0,#F64D_FA1
LD r8,r0,#F64D_FA0
BOOL.14 r5,r5,r8
CMP r5,r0
JMP[NE] @fd_nan
fd_nan_b:
LD r6,r0,#F64D_EB
CMP r6,r7
JMP[NE] @fd_finite
LD r5,r0,#F64D_FB1
LD r8,r0,#F64D_FB0
BOOL.14 r5,r5,r8
CMP r5,r0
JMP[NE] @fd_nan
fd_finite:
; a == inf
LD r6,r0,#F64D_EA
MOVI r7,0x7FF
CMP r6,r7
JMP[NE] @fd_b_inf
LD r6,r0,#F64D_EB
CMP r6,r7
JMP[EQ] @fd_nan
JMP @fd_inf
fd_b_inf:
LD r6,r0,#F64D_EB
CMP r6,r7
JMP[NE] @fd_b_zero
JMP @fd_zero
fd_b_zero:
LD r6,r0,#F64D_EB
CMP r6,r0
JMP[NE] @fd_a_zero
LD r5,r0,#F64D_FB1
LD r8,r0,#F64D_FB0
BOOL.14 r5,r5,r8
CMP r5,r0
JMP[NE] @fd_a_zero
; b == 0
LD r6,r0,#F64D_EA
CMP r6,r0
JMP[NE] @fd_inf
LD r5,r0,#F64D_FA1
LD r8,r0,#F64D_FA0
BOOL.14 r5,r5,r8
CMP r5,r0
JMP[EQ] @fd_nan
JMP @fd_inf
fd_a_zero:
; a == 0 -> signed zero
LD r6,r0,#F64D_EA
CMP r6,r0
JMP[NE] @fd_unpack
LD r5,r0,#F64D_FA1
LD r8,r0,#F64D_FA0
BOOL.14 r5,r5,r8
CMP r5,r0
JMP[EQ] @fd_zero
fd_unpack:
; ma
LD r6,r0,#F64D_EA
CMP r6,r0
JMP[EQ] @fd_a_sub
LD r5,r0,#F64D_FA1
LA r7,0x00100000
BOOL.14 r5,r5,r7
ST r5,r0,#F64D_MA1
LD r5,r0,#F64D_FA0
ST r5,r0,#F64D_MA0
JMP @fd_unpack_b
fd_a_sub:
; Normalize a subnormal significand into [1,2) so the quotient fits 56 bits.
LD r1,r0,#F64D_FA0
LD r2,r0,#F64D_FA1
MOVI r3,0
fd_a_norm_l:
LA r7,0x00100000
BOOL.8 r8,r2,r7
CMP r8,r0
JMP[NE] @fd_a_norm_d
SHL r2,r2,1
SHR r6,r1,31
BOOL.14 r2,r2,r6
SHL r1,r1,1
ADD r3,r3,r13
JMP @fd_a_norm_l
fd_a_norm_d:
MOVI r6,1
SUB r6,r6,r3
ST r6,r0,#F64D_EA
ST r1,r0,#F64D_MA0
ST r2,r0,#F64D_MA1
fd_unpack_b:
; mb
LD r6,r0,#F64D_EB
CMP r6,r0
JMP[EQ] @fd_b_sub
LD r5,r0,#F64D_FB1
LA r7,0x00100000
BOOL.14 r5,r5,r7
ST r5,r0,#F64D_MB1
LD r5,r0,#F64D_FB0
ST r5,r0,#F64D_MB0
JMP @fd_div_start
fd_b_sub:
LD r1,r0,#F64D_FB0
LD r2,r0,#F64D_FB1
MOVI r3,0
fd_b_norm_l:
LA r7,0x00100000
BOOL.8 r8,r2,r7
CMP r8,r0
JMP[NE] @fd_b_norm_d
SHL r2,r2,1
SHR r6,r1,31
BOOL.14 r2,r2,r6
SHL r1,r1,1
ADD r3,r3,r13
JMP @fd_b_norm_l
fd_b_norm_d:
MOVI r6,1
SUB r6,r6,r3
ST r6,r0,#F64D_EB
ST r1,r0,#F64D_MB0
ST r2,r0,#F64D_MB1
fd_div_start:
; q = 0, r = ma
ST r0,r0,#F64D_Q0
ST r0,r0,#F64D_Q1
LD r1,r0,#F64D_MA0
LD r2,r0,#F64D_MA1
ST r1,r0,#F64D_R0
ST r2,r0,#F64D_R1
; if r >= mb: r -= mb; q = 1
LD r3,r0,#F64D_MB0
LD r4,r0,#F64D_MB1
CALL @f64_cmp64
CMPS r1,r0
JMP[LT] @fd_loop_init
LD r1,r0,#F64D_R0
LD r2,r0,#F64D_R1
LD r3,r0,#F64D_MB0
LD r4,r0,#F64D_MB1
CALL @f64_sub64
ST r1,r0,#F64D_R0
ST r2,r0,#F64D_R1
MOVI r5,1
ST r5,r0,#F64D_Q0
fd_loop_init:
MOVI r5,55
ST r5,r0,#F64D_I
fd_loop:
; r <<= 1
LD r1,r0,#F64D_R0
LD r2,r0,#F64D_R1
CALL @f64_shl1
ST r1,r0,#F64D_R0
ST r2,r0,#F64D_R1
; q <<= 1
LD r1,r0,#F64D_Q0
LD r2,r0,#F64D_Q1
CALL @f64_shl1
ST r1,r0,#F64D_Q0
ST r2,r0,#F64D_Q1
; if r >= mb: r -= mb; q |= 1
LD r1,r0,#F64D_R0
LD r2,r0,#F64D_R1
LD r3,r0,#F64D_MB0
LD r4,r0,#F64D_MB1
CALL @f64_cmp64
CMPS r1,r0
JMP[LT] @fd_next
LD r1,r0,#F64D_R0
LD r2,r0,#F64D_R1
LD r3,r0,#F64D_MB0
LD r4,r0,#F64D_MB1
CALL @f64_sub64
ST r1,r0,#F64D_R0
ST r2,r0,#F64D_R1
LD r1,r0,#F64D_Q0
MOVI r2,1
BOOL.14 r1,r1,r2
ST r1,r0,#F64D_Q0
fd_next:
LD r5,r0,#F64D_I
SUB r5,r5,r13
ST r5,r0,#F64D_I
CMP r5,r0
JMP[NE] @fd_loop
; sticky remainder
LD r1,r0,#F64D_R0
LD r2,r0,#F64D_R1
BOOL.14 r1,r1,r2
CMP r1,r0
JMP[EQ] @fd_qdone
LD r1,r0,#F64D_Q0
MOVI r2,1
BOOL.14 r1,r1,r2
ST r1,r0,#F64D_Q0
fd_qdone:
; e = ea - eb + 1023
LD r1,r0,#F64D_EA
LD r2,r0,#F64D_EB
SUB r1,r1,r2
ADDI r1,r1,1023
ST r1,r0,#F64D_E
; normalize q to bit 55
LD r1,r0,#F64D_Q1
LA r2,0x00800000
BOOL.8 r3,r1,r2
CMP r3,r0
JMP[NE] @f64fd_pack
LA r2,0x00400000
BOOL.8 r3,r1,r2
CMP r3,r0
JMP[EQ] @fd_shift2
LD r1,r0,#F64D_Q0
LD r2,r0,#F64D_Q1
CALL @f64_shl1
ST r1,r0,#F64D_Q0
ST r2,r0,#F64D_Q1
LD r1,r0,#F64D_E
SUB r1,r1,r13
ST r1,r0,#F64D_E
JMP @f64fd_pack
fd_shift2:
LD r1,r0,#F64D_Q0
LD r2,r0,#F64D_Q1
MOVI r3,2
CALL @f64_shl_n
ST r1,r0,#F64D_Q0
ST r2,r0,#F64D_Q1
LD r1,r0,#F64D_E
SUB r1,r1,r13
SUB r1,r1,r13
ST r1,r0,#F64D_E
f64fd_pack:
LD r1,r0,#F64D_Q0
LD r2,r0,#F64D_Q1
BOOL.14 r1,r1,r2
CMP r1,r0
JMP[EQ] @fd_zero
LD r1,r0,#F64D_Q0
ST r1,r0,#F64_MLO
LD r1,r0,#F64D_Q1
LA r2,0x00FFFFFF
BOOL.8 r1,r1,r2
ST r1,r0,#F64_MHI
LD r1,r0,#F64D_E
ST r1,r0,#F64_E
LD r1,r0,#F64D_SIGN
ST r1,r0,#F64_SA
CALL @f64_pack
JMP @f64fd_done
fd_inf:
LD r5,r0,#F64D_SIGN
SHL r5,r5,31
LA r6,0x7FF00000
BOOL.14 r2,r5,r6
MOVI r1,0
JMP @f64fd_done
fd_zero:
LD r5,r0,#F64D_SIGN
SHL r5,r5,31
ADD r2,r5,r0
MOVI r1,0
JMP @f64fd_done
fd_nan:
MOVI r1,0
LA r2,0x7FF80000
f64fd_done:
LD r15,r0,#F64D_RET
RET

; ---- binary64 compare (phase 6d) ------------------------------------
.equ F64C_RET 0xF0A80
.equ F64C_WRET 0xF0A81
.equ F64C_ALO 0xF0A82
.equ F64C_AHI 0xF0A83
.equ F64C_BLO 0xF0A84
.equ F64C_BHI 0xF0A85
.equ F64C_SA  0xF0A86
.equ F64C_SB  0xF0A87
.equ F64C_ORD_RET 0xF0A88

; f64_cmp: r1/r2 vs r3/r4 -> r1=-1/0/1 (raw total order, NaN not special)
f64_cmp:
ST r15,r0,#F64C_RET
ST r1,r0,#F64C_ALO
ST r2,r0,#F64C_AHI
ST r3,r0,#F64C_BLO
ST r4,r0,#F64C_BHI
SHR r5,r2,31
ST r5,r0,#F64C_SA
SHR r6,r4,31
ST r6,r0,#F64C_SB
LA r7,0x7FFFFFFF
BOOL.8 r2,r2,r7
BOOL.8 r4,r4,r7
; both magnitudes zero (handles +0 vs -0)
BOOL.14 r7,r1,r2
BOOL.14 r8,r3,r4
BOOL.14 r7,r7,r8
CMP r7,r0
JMP[EQ] @fc_zero
; differing signs: negative is less
CMP r5,r6
JMP[EQ] @fc_same
CMP r5,r0
JMP[EQ] @fc_one
JMP @fc_neg1
fc_same:
CALL @f64_cmp64
CMPS r1,r0
JMP[EQ] @fc_zero
JMP[LT] @fc_mag_lt
; magnitude a > b
CMP r5,r0
JMP[EQ] @fc_one
JMP @fc_neg1
fc_mag_lt:
CMP r5,r0
JMP[EQ] @fc_neg1
JMP @fc_one
fc_one:
MOVI r1,1
JMP @fc_done
fc_neg1:
LA r1,0xFFFFFFFF
JMP @fc_done
fc_zero:
MOVI r1,0
fc_done:
LD r15,r0,#F64C_RET
RET

; f64_cmp_ord: r1=(-1/0/1), r2=unordered(0/1).  Saves r15 in F64C_WRET?
; Callers save their own r15; this helper restores its CALL link.
f64_cmp_ord:
ST r15,r0,#F64C_ORD_RET
ST r1,r0,#F64C_ALO
ST r2,r0,#F64C_AHI
ST r3,r0,#F64C_BLO
ST r4,r0,#F64C_BHI
LD r1,r0,#F64C_ALO
LD r2,r0,#F64C_AHI
CALL @f64_isnan
CMP r1,r0
JMP[NE] @fco_un
LD r1,r0,#F64C_BLO
LD r2,r0,#F64C_BHI
CALL @f64_isnan
CMP r1,r0
JMP[NE] @fco_un
LD r1,r0,#F64C_ALO
LD r2,r0,#F64C_AHI
LD r3,r0,#F64C_BLO
LD r4,r0,#F64C_BHI
CALL @f64_cmp
MOVI r2,0
LD r15,r0,#F64C_ORD_RET
RET
fco_un:
MOVI r1,0
MOVI r2,1
LD r15,r0,#F64C_ORD_RET
RET

; Ordered predicates: r1=1/0.  NaN makes lt/le/gt/ge/eq false and ne true.
f64_lt:
ST r15,r0,#F64C_WRET
CALL @f64_cmp_ord
CMP r2,r0
JMP[NE] @flt_false
CMPS r1,r0
JMP[GE] @flt_false
MOVI r1,1
JMP @flt_done
flt_false:
MOVI r1,0
flt_done:
LD r15,r0,#F64C_WRET
RET

f64_le:
ST r15,r0,#F64C_WRET
CALL @f64_cmp_ord
CMP r2,r0
JMP[NE] @fle_false
CMPS r1,r0
JMP[GT] @fle_false
MOVI r1,1
JMP @fle_done
fle_false:
MOVI r1,0
fle_done:
LD r15,r0,#F64C_WRET
RET

f64_gt:
ST r15,r0,#F64C_WRET
CALL @f64_cmp_ord
CMP r2,r0
JMP[NE] @fgt_false
CMPS r1,r0
JMP[LE] @fgt_false
MOVI r1,1
JMP @fgt_done
fgt_false:
MOVI r1,0
fgt_done:
LD r15,r0,#F64C_WRET
RET

f64_ge:
ST r15,r0,#F64C_WRET
CALL @f64_cmp_ord
CMP r2,r0
JMP[NE] @fge_false
CMPS r1,r0
JMP[LT] @fge_false
MOVI r1,1
JMP @fge_done
fge_false:
MOVI r1,0
fge_done:
LD r15,r0,#F64C_WRET
RET

f64_eq:
ST r15,r0,#F64C_WRET
CALL @f64_cmp_ord
CMP r2,r0
JMP[NE] @feq_false
CMP r1,r0
JMP[NE] @feq_false
MOVI r1,1
JMP @feq_done
feq_false:
MOVI r1,0
feq_done:
LD r15,r0,#F64C_WRET
RET

f64_ne:
ST r15,r0,#F64C_WRET
CALL @f64_cmp_ord
CMP r2,r0
JMP[NE] @fne_true
CMP r1,r0
JMP[EQ] @fne_false
fne_true:
MOVI r1,1
JMP @fne_done
fne_false:
MOVI r1,0
fne_done:
LD r15,r0,#F64C_WRET
RET

; ---- binary64 square root (phase 6e) --------------------------------
; Integer restoring square root of the 53-bit significand scaled by 2^58,
; then the same 56-bit guard field and f64_pack rounding as mul/div.
.equ F64S_RET  0xF0AA0
.equ F64S_EA   0xF0AA1
.equ F64S_FA0  0xF0AA2
.equ F64S_FA1  0xF0AA3
.equ F64S_M0   0xF0AA4
.equ F64S_M1   0xF0AA5
.equ F64S_HALF 0xF0AA6
.equ F64S_S    0xF0AA7
.equ F64S_E    0xF0AA8
.equ F64S_N0   0xF0AA9
.equ F64S_N1   0xF0AAA
.equ F64S_N2   0xF0AAB
.equ F64S_N3   0xF0AAC
.equ F64S_REM0 0xF0AAD
.equ F64S_REM1 0xF0AAE
.equ F64S_ROOT0 0xF0AAF
.equ F64S_ROOT1 0xF0AB0
.equ F64S_CNT  0xF0AB1
.equ F64S_MSB  0xF0AB2
.equ F64S_STK  0xF0AB3

f64_sqrt:
ST r15,r0,#F64S_RET
ST r1,r0,#F64_ALO
ST r2,r0,#F64_AHI
; sign / exponent / fraction
SHR r3,r2,31
SHR r4,r2,20
MOVI r5,0x7FF
BOOL.8 r4,r4,r5
LA r5,0x000FFFFF
BOOL.8 r6,r2,r5
ST r6,r0,#F64S_FA1
ST r1,r0,#F64S_FA0
; zero (preserve -0)
CMP r4,r0
JMP[NE] @fs_not_zero
BOOL.14 r5,r6,r1
CMP r5,r0
JMP[EQ] @fs_return
fs_not_zero:
; negative -> NaN
CMP r3,r0
JMP[NE] @fs_nan
; inf / NaN
MOVI r5,0x7FF
CMP r4,r5
JMP[NE] @fs_finite
BOOL.14 r5,r6,r1
CMP r5,r0
JMP[NE] @fs_nan
JMP @fs_inf
fs_finite:
; normalize subnormal / unpack
CMP r4,r0
JMP[EQ] @fs_sub
LA r5,0x00100000
BOOL.14 r6,r6,r5
ST r6,r0,#F64S_M1
ST r1,r0,#F64S_M0
JMP @fs_have_m
fs_sub:
LD r1,r0,#F64S_FA0
LD r2,r0,#F64S_FA1
MOVI r3,0
fs_sub_l:
LA r5,0x00100000
BOOL.8 r6,r2,r5
CMP r6,r0
JMP[NE] @fs_sub_d
SHL r2,r2,1
SHR r6,r1,31
BOOL.14 r2,r2,r6
SHL r1,r1,1
ADD r3,r3,r13
JMP @fs_sub_l
fs_sub_d:
MOVI r4,1
SUB r4,r4,r3          ; effective exponent field
ST r4,r0,#F64S_EA
ST r1,r0,#F64S_M0
ST r2,r0,#F64S_M1
JMP @fs_scaled
fs_have_m:
ST r4,r0,#F64S_EA
fs_scaled:
; E = ea - 1023, k = E - 52, p = k&1, half = (k-p)/2
LD r1,r0,#F64S_EA
ADDI r1,r1,-1023
ADDI r1,r1,-52         ; k
MOVI r2,1
BOOL.8 r3,r1,r2        ; p
MOVI r2,0
ADD r2,r3,r0
ST r2,r0,#F64S_HALF    ; reuse HALF as p for now
SUB r1,r1,r3           ; k-p
SAR r1,r1,1
ST r1,r0,#F64S_HALF
; N = m << (58+p)
LD r1,r0,#F64S_M0
LD r2,r0,#F64S_M1
CMP r3,r0
JMP[NE] @fs_n_p1
SHL r3,r1,26
ST r3,r0,#F64S_N1
SHL r4,r2,26
SHR r5,r1,6
BOOL.14 r4,r4,r5
ST r4,r0,#F64S_N2
SHR r5,r2,6
ST r5,r0,#F64S_N3
ST r0,r0,#F64S_N0
JMP @fs_root
fs_n_p1:
SHL r3,r1,27
ST r3,r0,#F64S_N1
SHL r4,r2,27
SHR r5,r1,5
BOOL.14 r4,r4,r5
ST r4,r0,#F64S_N2
SHR r5,r2,5
ST r5,r0,#F64S_N3
ST r0,r0,#F64S_N0
fs_root:
; rem=0, root=0, cnt=56
ST r0,r0,#F64S_REM0
ST r0,r0,#F64S_REM1
ST r0,r0,#F64S_ROOT0
ST r0,r0,#F64S_ROOT1
MOVI r5,56
ST r5,r0,#F64S_CNT
fs_loop:
; pair = (N3>>14)&3
LD r5,r0,#F64S_N3
SHR r5,r5,14
MOVI r6,3
BOOL.8 r5,r5,r6
; rem = (rem<<2)|pair
LD r1,r0,#F64S_REM0
LD r2,r0,#F64S_REM1
CALL @f64_shl1
CALL @f64_shl1
BOOL.14 r1,r1,r5
ST r1,r0,#F64S_REM0
ST r2,r0,#F64S_REM1
; N <<= 2
LD r1,r0,#F64S_N0
LD r2,r0,#F64S_N1
LD r3,r0,#F64S_N2
LD r4,r0,#F64S_N3
SHR r6,r3,30
SHL r4,r4,2
BOOL.14 r4,r4,r6
SHR r6,r2,30
SHL r3,r3,2
BOOL.14 r3,r3,r6
SHR r6,r1,30
SHL r2,r2,2
BOOL.14 r2,r2,r6
SHL r1,r1,2
ST r1,r0,#F64S_N0
ST r2,r0,#F64S_N1
ST r3,r0,#F64S_N2
ST r4,r0,#F64S_N3
; root <<= 1
LD r1,r0,#F64S_ROOT0
LD r2,r0,#F64S_ROOT1
CALL @f64_shl1
ST r1,r0,#F64S_ROOT0
ST r2,r0,#F64S_ROOT1
; trial = (root << 1) | 1; if rem >= trial: rem -= trial, root |= 1
LD r1,r0,#F64S_ROOT0
LD r2,r0,#F64S_ROOT1
CALL @f64_shl1
MOVI r5,1
BOOL.14 r3,r1,r5
ADD r4,r2,r0
LD r1,r0,#F64S_REM0
LD r2,r0,#F64S_REM1
CALL @f64_cmp64
CMPS r1,r0
JMP[LT] @fs_next
LD r1,r0,#F64S_REM0
LD r2,r0,#F64S_REM1
CALL @f64_sub64
ST r1,r0,#F64S_REM0
ST r2,r0,#F64S_REM1
LD r1,r0,#F64S_ROOT0
MOVI r2,1
BOOL.14 r1,r1,r2
ST r1,r0,#F64S_ROOT0
fs_next:
LD r5,r0,#F64S_CNT
SUB r5,r5,r13
ST r5,r0,#F64S_CNT
CMP r5,r0
JMP[NE] @fs_loop
; sticky from the final remainder
LD r1,r0,#F64S_REM0
LD r2,r0,#F64S_REM1
BOOL.14 r1,r1,r2
CMP r1,r0
JMP[EQ] @fs_stk0
MOVI r1,1
JMP @fs_stk_set
fs_stk0:
MOVI r1,0
fs_stk_set:
ST r1,r0,#F64S_STK
; msb of root
LD r1,r0,#F64S_ROOT1
CMP r1,r0
JMP[EQ] @fs_msb_lo
CALL @f64_hi32
ADDI r1,r1,32
JMP @fs_msb_done
fs_msb_lo:
LD r1,r0,#F64S_ROOT0
CALL @f64_hi32
fs_msb_done:
ST r1,r0,#F64S_MSB
ST r0,r0,#F64S_S
; normalize root to msb 55
fs_norm_l:
LD r1,r0,#F64S_MSB
MOVI r2,55
CMP r1,r2
JMP[GE] @fs_norm_r
LD r1,r0,#F64S_ROOT0
LD r2,r0,#F64S_ROOT1
CALL @f64_shl1
ST r1,r0,#F64S_ROOT0
ST r2,r0,#F64S_ROOT1
LD r1,r0,#F64S_S
SUB r1,r1,r13
ST r1,r0,#F64S_S
LD r1,r0,#F64S_MSB
ADD r1,r1,r13
ST r1,r0,#F64S_MSB
JMP @fs_norm_l
fs_norm_r:
LD r1,r0,#F64S_MSB
MOVI r2,55
CMP r1,r2
JMP[LE] @fs_norm_done
; sticky |= root0 & 1; root >>= 1
LD r1,r0,#F64S_ROOT0
MOVI r2,1
BOOL.8 r3,r1,r2
LD r4,r0,#F64S_STK
BOOL.14 r4,r4,r3
ST r4,r0,#F64S_STK
LD r1,r0,#F64S_ROOT0
LD r2,r0,#F64S_ROOT1
CALL @f64_shr1
ST r1,r0,#F64S_ROOT0
ST r2,r0,#F64S_ROOT1
LD r1,r0,#F64S_S
ADD r1,r1,r13
ST r1,r0,#F64S_S
LD r1,r0,#F64S_MSB
SUB r1,r1,r13
ST r1,r0,#F64S_MSB
JMP @fs_norm_r
fs_norm_done:
; sticky -> low bit
LD r1,r0,#F64S_STK
CMP r1,r0
JMP[EQ] @fs_pack
LD r1,r0,#F64S_ROOT0
MOVI r2,1
BOOL.14 r1,r1,r2
ST r1,r0,#F64S_ROOT0
fs_pack:
; e = 1049 + S + half
LD r1,r0,#F64S_S
ADDI r1,r1,1049
LD r2,r0,#F64S_HALF
ADD r1,r1,r2
ST r1,r0,#F64_E
LD r1,r0,#F64S_ROOT0
ST r1,r0,#F64_MLO
LD r1,r0,#F64S_ROOT1
LA r2,0x00FFFFFF
BOOL.8 r1,r1,r2
ST r1,r0,#F64_MHI
ST r0,r0,#F64_SA
CALL @f64_pack
JMP @fs_done
fs_return:
LD r1,r0,#F64_ALO
LD r2,r0,#F64_AHI
JMP @fs_done
fs_inf:
MOVI r1,0
LA r2,0x7FF00000
JMP @fs_done
fs_nan:
MOVI r1,0
LA r2,0x7FF80000
fs_done:
LD r15,r0,#F64S_RET
RET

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
ST r15,r0,#F64_RET
CALL @f64_d2ll
LD r15,r0,#F64_RET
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
fpk_exp:
LD r6,r0,#F64_E
MOVI r7,0x7FF
CMP r6,r7
JMP[GE] @fpk_inf
CMPS r6,r0
JMP[LE] @fpk_zero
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
CMP r1,r0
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

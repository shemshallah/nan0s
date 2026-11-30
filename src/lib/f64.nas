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

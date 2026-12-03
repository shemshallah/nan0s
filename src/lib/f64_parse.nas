; f64_parse.nas - IEEE binary64 decimal parsing (ABI64 phase 6).
;
; f64_strtod: r1 = byte pointer to a NUL-terminated decimal string
;             -> r1=low word, r2=high word, r3=end pointer.
; Accepts optional whitespace/sign, digits, one '.', and an optional
; e/E exponent.  It also accepts C99 0x/0X hexadecimal constants with an
; optional p/P binary exponent.  Keeps up to 19 decimal (16 hex)
; significant digits, rounds to nearest even and applies the 128-bit
; power table in f64_pow10x.nas with one final rounding.  inf/nan are
; recognized.  Random 20..40 digit inputs are covered by ncc_strtod_long;
; exact decimal midpoints that need more than 19 significant digits are
; resolved by f64_mid.nas against the exact midpoint expansion
; (f64_midpoint_gate).
.include "f64_pow10x.nas"

.equ F64S_RET   0xF0C00
.equ F64S_PTR   0xF0C01
.equ F64S_END   0xF0C02
.equ F64S_NEG   0xF0C03
.equ F64S_ANY   0xF0C04
.equ F64S_SIG   0xF0C05
.equ F64S_FRAC  0xF0C06
.equ F64S_KEPT  0xF0C07
.equ F64S_DROP  0xF0C08
.equ F64S_FRACD 0xF0C09
.equ F64S_EXP   0xF0C0A
.equ F64S_ESIGN 0xF0C0B
.equ F64S_EDIG  0xF0C0C
.equ F64S_FIRST 0xF0C0D
.equ F64S_STICK 0xF0C0E
.equ F64S_M0    0xF0C0F
.equ F64S_M1    0xF0C10
.equ F64S_DEXP  0xF0C11
.equ F64S_DLO   0xF0C12
.equ F64S_DHI   0xF0C13
.equ F64S_K     0xF0C14
.equ F64S_ORIG  0xF0C15
.equ F64S_EPOS  0xF0C16
.equ F64S_EDCNT 0xF0C17

; ---- exact-enough decimal scaling (phase 6g) -----------------------
; The table stores 10^k as a 128-bit significand plus a signed binary
; shift.  Multiplying a 64-bit decimal mantissa by that significand is
; exact in 192 bits; the single final rounding is done by f64_pack, so
; values with at most 19 significant digits do not pick up the double
; rounding of an integer->binary64 conversion followed by a power of ten.
.equ F64S_XRET  0xF0C20
.equ F64S_M0S   0xF0C21
.equ F64S_M1S   0xF0C22
.equ F64S_P0    0xF0C23
.equ F64S_P1    0xF0C24
.equ F64S_P2    0xF0C25
.equ F64S_P3    0xF0C26
.equ F64S_PSH   0xF0C27
.equ F64S_PSTK  0xF0C28
.equ F64S_C0    0xF0C29
.equ F64S_C1    0xF0C2A
.equ F64S_C2    0xF0C2B
.equ F64S_C3    0xF0C2C
.equ F64S_C4    0xF0C2D
.equ F64S_C5    0xF0C2E
.equ F64S_C6    0xF0C2F
.equ F64S_MSB   0xF0C30
.equ F64S_STK   0xF0C31
.equ F64S_ESC   0xF0C32

; f64_muladd32: C[k..5] += r1*r2, k in r3.
f64_muladd32:
MUL r4,r1,r2
MULHU r5,r1,r2
LA r6,#F64S_C0
ADD r6,r6,r3
LD r7,r6,0
ADD r7,r7,r4
ST r7,r6,0
CMP r7,r4
MOVI r8,0
MOVI[LT] r8,1
ADD r9,r5,r8
ADD r6,r6,r13
LD r7,r6,0
ADD r7,r7,r9
ST r7,r6,0
CMP r7,r9
MOVI r8,0
MOVI[LT] r8,1
ADD r6,r6,r13
f64ma_l:
CMP r8,r0
JMP[EQ] @f64ma_d
LD r7,r6,0
ADD r7,r7,r8
ST r7,r6,0
CMP r7,r8
MOVI r8,0
MOVI[LT] r8,1
ADD r6,r6,r13
JMP @f64ma_l
f64ma_d:
RET

; f64_scale_pow10: r1=lo r2=hi unsigned mantissa, r3=signed decimal exp
; -> r1=lo r2=hi binary64.  Zero keeps the caller's sign handling; finite
; out-of-range values become inf or signed zero.
f64_scale_pow10:
ST r15,r0,#F64S_XRET
ST r1,r0,#F64S_M0S
ST r2,r0,#F64S_M1S
MOVI r4,308
CMPS r3,r4
JMP[GT] @f64sc_inf
LA r4,-400
CMPS r3,r4
JMP[LT] @f64sc_zero
LD r4,r0,#F64S_M0S
LD r5,r0,#F64S_M1S
BOOL.14 r4,r4,r5
CMP r4,r0
JMP[EQ] @f64sc_zero
ADDI r3,r3,400
MOVI r5,6
MUL r5,r3,r5
LA r6,@f64_pow10x
ADD r5,r5,r6
LD r4,r5,0
ST r4,r0,#F64S_P0
LD r4,r5,1
ST r4,r0,#F64S_P1
LD r4,r5,2
ST r4,r0,#F64S_P2
LD r4,r5,3
ST r4,r0,#F64S_P3
LD r4,r5,4
ST r4,r0,#F64S_PSH
LD r4,r5,5
ST r4,r0,#F64S_PSTK
ST r0,r0,#F64S_C0
ST r0,r0,#F64S_C1
ST r0,r0,#F64S_C2
ST r0,r0,#F64S_C3
ST r0,r0,#F64S_C4
ST r0,r0,#F64S_C5
ST r0,r0,#F64S_C6
ST r0,r0,#F64S_STK
LD r1,r0,#F64S_M0S
LD r2,r0,#F64S_P0
MOVI r3,0
CALL @f64_muladd32
LD r1,r0,#F64S_M0S
LD r2,r0,#F64S_P1
MOVI r3,1
CALL @f64_muladd32
LD r1,r0,#F64S_M0S
LD r2,r0,#F64S_P2
MOVI r3,2
CALL @f64_muladd32
LD r1,r0,#F64S_M0S
LD r2,r0,#F64S_P3
MOVI r3,3
CALL @f64_muladd32
LD r1,r0,#F64S_M1S
LD r2,r0,#F64S_P0
MOVI r3,1
CALL @f64_muladd32
LD r1,r0,#F64S_M1S
LD r2,r0,#F64S_P1
MOVI r3,2
CALL @f64_muladd32
LD r1,r0,#F64S_M1S
LD r2,r0,#F64S_P2
MOVI r3,3
CALL @f64_muladd32
LD r1,r0,#F64S_M1S
LD r2,r0,#F64S_P3
MOVI r3,4
CALL @f64_muladd32
; msb of the 192-bit product
LD r1,r0,#F64S_C5
CMP r1,r0
JMP[EQ] @f64sc_m4
CALL @f64_hi32
ADDI r1,r1,160
JMP @f64sc_msb
f64sc_m4:
LD r1,r0,#F64S_C4
CMP r1,r0
JMP[EQ] @f64sc_m3
CALL @f64_hi32
ADDI r1,r1,128
JMP @f64sc_msb
f64sc_m3:
LD r1,r0,#F64S_C3
CMP r1,r0
JMP[EQ] @f64sc_m2
CALL @f64_hi32
ADDI r1,r1,96
JMP @f64sc_msb
f64sc_m2:
LD r1,r0,#F64S_C2
CMP r1,r0
JMP[EQ] @f64sc_m1
CALL @f64_hi32
ADDI r1,r1,64
JMP @f64sc_msb
f64sc_m1:
LD r1,r0,#F64S_C1
CMP r1,r0
JMP[EQ] @f64sc_m0
CALL @f64_hi32
ADDI r1,r1,32
JMP @f64sc_msb
f64sc_m0:
LD r1,r0,#F64S_C0
CALL @f64_hi32
f64sc_msb:
ST r1,r0,#F64S_MSB
; biased exponent from the unnormalized leading bit
LD r2,r0,#F64S_PSH
ADD r1,r1,r2
ADDI r1,r1,1023
ST r1,r0,#F64S_ESC
; normalize to bit 55, collecting shifted-out bits as sticky
f64sc_nr:
LD r1,r0,#F64S_MSB
MOVI r2,55
CMP r1,r2
JMP[LE] @f64sc_nl
; right shift C0..C5 by one
LD r3,r0,#F64S_C0
MOVI r4,1
BOOL.8 r5,r3,r4
LD r6,r0,#F64S_STK
BOOL.14 r6,r6,r5
ST r6,r0,#F64S_STK
LA r6,#F64S_C0
MOVI r7,5
f64sc_rs:
SHR r3,r3,1
LD r8,r6,1
SHL r9,r8,31
BOOL.14 r3,r3,r9
ST r3,r6,0
ADD r6,r6,r13
ADD r3,r8,r0
SUB r7,r7,r13
CMP r7,r0
JMP[NE] @f64sc_rs
SHR r3,r3,1
ST r3,r6,0
LD r1,r0,#F64S_MSB
SUB r1,r1,r13
ST r1,r0,#F64S_MSB
JMP @f64sc_nr
f64sc_nl:
CMP r1,r2
JMP[EQ] @f64sc_norm_d
; left shift C0..C5 by one, carrying the top bit upward
LA r6,#F64S_C0
LD r3,r6,0
MOVI r7,5
MOVI r5,0
f64sc_ls:
SHR r4,r3,31
SHL r3,r3,1
BOOL.14 r3,r3,r5
ST r3,r6,0
ADD r6,r6,r13
LD r8,r6,0
ADD r3,r8,r0
ADD r5,r4,r0
SUB r7,r7,r13
CMP r7,r0
JMP[NE] @f64sc_ls
SHR r4,r3,31
SHL r3,r3,1
BOOL.14 r3,r3,r5
ST r3,r6,0
LD r1,r0,#F64S_MSB
ADD r1,r1,r13
ST r1,r0,#F64S_MSB
JMP @f64sc_nr
f64sc_norm_d:
; sticky from the table remainder
LD r1,r0,#F64S_PSTK
CMP r1,r0
JMP[EQ] @f64sc_stk
MOVI r1,1
ST r1,r0,#F64S_STK
f64sc_stk:
LD r1,r0,#F64S_C0
LD r2,r0,#F64S_C1
LA r3,0x00FFFFFF
BOOL.8 r2,r2,r3
LD r3,r0,#F64S_STK
CMP r3,r0
JMP[EQ] @f64sc_pack
MOVI r3,1
BOOL.14 r1,r1,r3
f64sc_pack:
ST r1,r0,#F64_MLO
ST r2,r0,#F64_MHI
LD r1,r0,#F64S_ESC
ST r1,r0,#F64_E
LD r1,r0,#F64S_NEG
ST r1,r0,#F64_SA
CALL @f64_pack
LD r15,r0,#F64S_XRET
RET
f64sc_inf:
LD r1,r0,#F64S_NEG
CMP r1,r0
JMP[EQ] @f64sc_inf_p
LA r2,0xFFF00000
MOVI r1,0
LD r15,r0,#F64S_XRET
RET
f64sc_inf_p:
LA r2,0x7FF00000
MOVI r1,0
LD r15,r0,#F64S_XRET
RET
f64sc_zero:
LD r1,r0,#F64S_NEG
CMP r1,r0
JMP[EQ] @f64sc_zero_p
LA r2,0x80000000
MOVI r1,0
LD r15,r0,#F64S_XRET
RET
f64sc_zero_p:
MOVI r1,0
MOVI r2,0
LD r15,r0,#F64S_XRET
RET


; ---- binary64 -> 18 significant decimal digits ----------------------
; f64_dtoa: r1=lo r2=hi (finite positive) -> r1=Dlo r2=Dhi r3=X
; where value = D * 10^(X-17) and 10^17 <= D < 10^18.  Uses the same
; 128-bit power table as parsing, so the digit string is exact for the
; 18-digit prefix (the table error is far below the rounding bit).
.equ F64D_RET    0xF0C40
.equ F64D_LO     0xF0C41
.equ F64D_HI     0xF0C42
.equ F64D_MLO    0xF0C43
.equ F64D_MHI    0xF0C44
.equ F64D_E2     0xF0C45
.equ F64D_X      0xF0C46
.equ F64D_K      0xF0C47
.equ F64D_SH     0xF0C48
.equ F64D_GUARD  0xF0C49
.equ F64D_STICK  0xF0C4A
.equ F64D_ITER   0xF0C4B
.equ F64D_DLO    0xF0C4C
.equ F64D_DHI    0xF0C4D
.equ F64D_N      0xF0C4E

f64_dtoa:
ST r15,r0,#F64D_RET
ST r1,r0,#F64D_LO
ST r2,r0,#F64D_HI
SHR r3,r2,20
MOVI r4,0x7FF
BOOL.8 r3,r3,r4
LA r4,0x000FFFFF
BOOL.8 r5,r2,r4
ST r5,r0,#F64D_MHI
CMP r3,r0
JMP[EQ] @f64p_sub
LA r6,0x00100000
BOOL.14 r5,r5,r6
ST r5,r0,#F64D_MHI
ADDI r3,r3,-1075
ST r3,r0,#F64D_E2
JMP @f64d_have
f64p_sub:
LA r3,-1074
ST r3,r0,#F64D_E2
f64d_have:
LD r1,r0,#F64D_LO
ST r1,r0,#F64D_MLO
LD r2,r0,#F64D_MHI
BOOL.14 r3,r1,r2
CMP r3,r0
JMP[NE] @f64d_nonzero
MOVI r1,0
MOVI r2,0
MOVI r3,0
JMP @f64d_ret
f64d_nonzero:
; bl = bit_length(m) + e2; n = bl - 1
LD r1,r0,#F64D_MHI
CMP r1,r0
JMP[EQ] @f64d_bl_lo
CALL @f64_hi32
ADDI r1,r1,33
JMP @f64d_bl_done
f64d_bl_lo:
LD r1,r0,#F64D_MLO
CALL @f64_hi32
ADDI r1,r1,1
f64d_bl_done:
LD r2,r0,#F64D_E2
ADD r1,r1,r2
ADDI r1,r1,-1
ST r1,r0,#F64D_N
; X = floor(n*30103/100000)
CMPS r1,r0
JMP[GE] @f64d_est_pos
SUB r4,r0,r1
MOVI r5,30103
MUL r6,r4,r5
LA r5,100000
DIVU r7,r6,r5
MODU r8,r6,r5
CMP r8,r0
JMP[EQ] @f64d_est_negq
ADDI r7,r7,1
f64d_est_negq:
SUB r7,r0,r7
ST r7,r0,#F64D_X
JMP @f64d_est_done
f64d_est_pos:
MOVI r5,30103
MUL r6,r1,r5
LA r5,100000
DIVU r7,r6,r5
ST r7,r0,#F64D_X
f64d_est_done:
ST r0,r0,#F64D_ITER
f64d_loop:
LD r3,r0,#F64D_X
MOVI r4,17
SUB r3,r4,r3
ST r3,r0,#F64D_K
; k is within [-291,341] for finite binary64
ADDI r3,r3,400
MOVI r4,6
MUL r3,r3,r4
LA r4,@f64_pow10x
ADD r4,r4,r3
LD r5,r4,0
ST r5,r0,#F64S_P0
LD r5,r4,1
ST r5,r0,#F64S_P1
LD r5,r4,2
ST r5,r0,#F64S_P2
LD r5,r4,3
ST r5,r0,#F64S_P3
LD r5,r4,4
ST r5,r0,#F64S_PSH
LD r5,r4,5
ST r5,r0,#F64S_PSTK
ST r0,r0,#F64S_C0
ST r0,r0,#F64S_C1
ST r0,r0,#F64S_C2
ST r0,r0,#F64S_C3
ST r0,r0,#F64S_C4
ST r0,r0,#F64S_C5
ST r0,r0,#F64S_C6
LD r1,r0,#F64D_MLO
LD r2,r0,#F64S_P0
MOVI r3,0
CALL @f64_muladd32
LD r1,r0,#F64D_MLO
LD r2,r0,#F64S_P1
MOVI r3,1
CALL @f64_muladd32
LD r1,r0,#F64D_MLO
LD r2,r0,#F64S_P2
MOVI r3,2
CALL @f64_muladd32
LD r1,r0,#F64D_MLO
LD r2,r0,#F64S_P3
MOVI r3,3
CALL @f64_muladd32
LD r1,r0,#F64D_MHI
LD r2,r0,#F64S_P0
MOVI r3,1
CALL @f64_muladd32
LD r1,r0,#F64D_MHI
LD r2,r0,#F64S_P1
MOVI r3,2
CALL @f64_muladd32
LD r1,r0,#F64D_MHI
LD r2,r0,#F64S_P2
MOVI r3,3
CALL @f64_muladd32
LD r1,r0,#F64D_MHI
LD r2,r0,#F64S_P3
MOVI r3,4
CALL @f64_muladd32
LD r1,r0,#F64D_E2
LD r2,r0,#F64S_PSH
ADD r1,r1,r2
ST r1,r0,#F64D_SH
CMPS r1,r0
JMP[LT] @f64d_right
; left shift the 192-bit product by sh
MOVI r4,0
ST r0,r0,#F64D_GUARD
ST r0,r0,#F64D_STICK
LD r4,r0,#F64D_SH
f64d_lcheck:
CMP r4,r0
JMP[EQ] @f64d_extract
LA r6,#F64S_C0
LD r3,r6,0
MOVI r7,5
MOVI r8,0
f64d_ls:
SHR r9,r3,31
SHL r3,r3,1
BOOL.14 r3,r3,r8
ST r3,r6,0
ADD r6,r6,r13
LD r10,r6,0
ADD r3,r10,r0
ADD r8,r9,r0
SUB r7,r7,r13
CMP r7,r0
JMP[NE] @f64d_ls
SHR r9,r3,31
SHL r3,r3,1
BOOL.14 r3,r3,r8
ST r3,r6,0
SUB r4,r4,r13
JMP @f64d_lcheck
f64d_right:
SUB r4,r0,r1
MOVI r5,0
MOVI r6,0
f64d_rcheck:
CMP r4,r0
JMP[EQ] @f64d_rdone
LD r7,r0,#F64D_STICK
BOOL.14 r7,r7,r5
ST r7,r0,#F64D_STICK
LD r7,r0,#F64S_C0
MOVI r8,1
BOOL.8 r5,r7,r8
LA r6,#F64S_C5
LD r3,r6,0
MOVI r7,5
MOVI r8,0
f64d_rs:
SHR r9,r3,1
MOVI r10,1
BOOL.8 r10,r3,r10
SHL r11,r8,31
BOOL.14 r9,r9,r11
ST r9,r6,0
ADD r8,r10,r0
SUB r6,r6,r13
LD r3,r6,0
SUB r7,r7,r13
CMP r7,r0
JMP[NE] @f64d_rs
SHR r9,r3,1
SHL r11,r8,31
BOOL.14 r9,r9,r11
ST r9,r6,0
SUB r4,r4,r13
JMP @f64d_rcheck
f64d_rdone:
ST r5,r0,#F64D_GUARD
f64d_extract:
LD r1,r0,#F64S_C0
LD r2,r0,#F64S_C1
LD r3,r0,#F64D_GUARD
CMP r3,r0
JMP[EQ] @f64d_noround
LD r4,r0,#F64D_STICK
CMP r4,r0
JMP[NE] @f64p_round
MOVI r4,1
BOOL.8 r4,r1,r4
CMP r4,r0
JMP[EQ] @f64d_noround
f64p_round:
ADD r1,r1,r13
CMP r1,r0
JMP[NE] @f64d_noround
ADD r2,r2,r13
f64d_noround:
; 1e18 = 0x0DE0B6B3A7640000, 1e17 = 0x016345785D8A0000
LA r3,0x0DE0B6B3
CMP r2,r3
JMP[GT] @f64d_big
JMP[LT] @f64d_smallchk
LA r3,0xA7640000
CMP r1,r3
JMP[GE] @f64d_big
f64d_smallchk:
LA r3,0x01634578
CMP r2,r3
JMP[LT] @f64d_small
JMP[GT] @f64d_ok
LA r3,0x5D8A0000
CMP r1,r3
JMP[LT] @f64d_small
f64d_ok:
ST r1,r0,#F64D_DLO
ST r2,r0,#F64D_DHI
LD r3,r0,#F64D_X
JMP @f64d_ret
f64d_big:
LD r3,r0,#F64D_X
ADD r3,r3,r13
ST r3,r0,#F64D_X
JMP @f64d_next
f64d_small:
LD r3,r0,#F64D_X
SUB r3,r3,r13
ST r3,r0,#F64D_X
f64d_next:
LD r3,r0,#F64D_ITER
ADD r3,r3,r13
ST r3,r0,#F64D_ITER
MOVI r4,6
CMP r3,r4
JMP[GE] @f64d_fail
JMP @f64d_loop
f64d_fail:
MOVI r1,0
MOVI r2,0
MOVI r3,0
f64d_ret:
LD r15,r0,#F64D_RET
RET

f64_hex_pack:
ST r15,r0,#F64S_XRET
LD r1,r0,#F64S_M0
LD r2,r0,#F64S_M1
BOOL.14 r3,r1,r2
CMP r3,r0
JMP[EQ] @f64h_zero
CMP r2,r0
JMP[EQ] @f64h_bl_lo
ADD r1,r2,r0
CALL @f64_hi32
ADDI r1,r1,33
JMP @f64h_bl
f64h_bl_lo:
LD r1,r0,#F64S_M0
CALL @f64_hi32
ADDI r1,r1,1
f64h_bl:
ST r1,r0,#F64S_K
; biased exponent = exp2 + bl - 1 + 1023
LD r3,r0,#F64S_EXP
ADD r3,r3,r1
ADDI r3,r3,1022
MOVI r4,56
CMP r1,r4
JMP[GT] @f64h_shr
SUB r4,r4,r1
LD r5,r0,#F64S_M0
LD r6,r0,#F64S_M1
f64h_lsl:
CMP r4,r0
JMP[EQ] @f64h_store
SHL r6,r6,1
SHR r7,r5,31
BOOL.14 r6,r6,r7
SHL r5,r5,1
SUB r4,r4,r13
JMP @f64h_lsl
f64h_store:
JMP @f64h_sticky
f64h_shr:
SUB r4,r1,r4
ST r4,r0,#F64S_DEXP
LD r5,r0,#F64S_M0
LD r6,r0,#F64S_M1
f64h_rsl:
CMP r4,r0
JMP[EQ] @f64h_rdone
SHR r5,r5,1
MOVI r7,1
BOOL.8 r7,r6,r7
SHL r7,r7,31
BOOL.14 r5,r5,r7
SHR r6,r6,1
SUB r4,r4,r13
JMP @f64h_rsl
f64h_rdone:
; mant56 low bits already hold the guard; fold bits below it into bit0
LD r8,r0,#F64S_DEXP
ADDI r8,r8,2
MOVI r9,1
MOVI r10,0
f64h_msh:
CMP r10,r8
JMP[EQ] @f64h_mdone
SHL r9,r9,1
ADD r10,r10,r13
JMP @f64h_msh
f64h_mdone:
SUB r9,r9,r13
LD r10,r0,#F64S_M0
BOOL.8 r10,r10,r9
CMP r10,r0
JMP[EQ] @f64h_nost
BOOL.14 r5,r5,r13
f64h_nost:
f64h_sticky:
LD r8,r0,#F64S_DROP
CMP r8,r0
JMP[EQ] @f64h_sticky_done
LD r8,r0,#F64S_FIRST
CMP r8,r0
JMP[NE] @f64h_sticky_set
LD r8,r0,#F64S_STICK
CMP r8,r0
JMP[EQ] @f64h_sticky_done
f64h_sticky_set:
BOOL.14 r5,r5,r13
f64h_sticky_done:
ST r5,r0,#F64_MLO
ST r6,r0,#F64_MHI
f64h_pack:
ST r3,r0,#F64_E
LD r3,r0,#F64S_NEG
ST r3,r0,#F64_SA
CALL @f64_pack
LD r15,r0,#F64S_XRET
RET
f64h_zero:
MOVI r1,0
MOVI r2,0
LD r3,r0,#F64S_NEG
CMP r3,r0
JMP[EQ] @f64h_zret
LA r2,0x80000000
f64h_zret:
LD r15,r0,#F64S_XRET
RET

f64_strtod:
ST r15,r0,#F64S_RET
ST r1,r0,#F64S_ORIG
ST r1,r0,#F64S_PTR
ST r1,r0,#F64S_END
ST r0,r0,#F64S_NEG
ST r0,r0,#F64S_ANY
ST r0,r0,#F64S_SIG
ST r0,r0,#F64S_FRAC
ST r0,r0,#F64S_KEPT
ST r0,r0,#F64S_DROP
ST r0,r0,#F64S_FRACD
ST r0,r0,#F64S_EXP
ST r0,r0,#F64S_EDIG
ST r0,r0,#F64S_FIRST
ST r0,r0,#F64S_STICK
ST r0,r0,#F64S_M0
ST r0,r0,#F64S_M1
MOVI r3,1
ST r3,r0,#F64S_ESIGN
; skip whitespace
f64s_ws:
LDB r2,r1,0
MOVI r9,32
CMP r2,r9
JMP[EQ] @f64s_wsn
MOVI r9,9
CMP r2,r9
JMP[EQ] @f64s_wsn
MOVI r9,10
CMP r2,r9
JMP[EQ] @f64s_wsn
MOVI r9,13
CMP r2,r9
JMP[EQ] @f64s_wsn
MOVI r9,11
CMP r2,r9
JMP[EQ] @f64s_wsn
MOVI r9,12
CMP r2,r9
JMP[NE] @f64s_sign
f64s_wsn:
ADDI r1,r1,1
JMP @f64s_ws
f64s_sign:
MOVI r9,43
CMP r2,r9
JMP[EQ] @f64s_plus
MOVI r9,45
CMP r2,r9
JMP[NE] @f64s_start
MOVI r3,1
ST r3,r0,#F64S_NEG
ADDI r1,r1,1
JMP @f64s_start
f64s_plus:
ADDI r1,r1,1
f64s_start:
ST r1,r0,#F64S_PTR
; 0x / 0X introduces a C99 hexadecimal floating constant
LDB r2,r1,0
MOVI r9,48
CMP r2,r9
JMP[NE] @f64s_special
LDB r2,r1,1
MOVI r9,120
CMP r2,r9
JMP[EQ] @f64s_hex
MOVI r9,88
CMP r2,r9
JMP[EQ] @f64s_hex
; inf / infinity / nan / nan(...) spellings
f64s_special:
LDB r2,r1,0
ADD r3,r2,r0
CALL @f64s_lower
MOVI r9,105
CMP r3,r9
JMP[EQ] @f64s_inf
MOVI r9,110
CMP r3,r9
JMP[EQ] @f64s_nan
JMP @f64s_digits
f64s_lower:
MOVI r9,90
CMP r3,r9
JMP[GT] @f64s_low_d
MOVI r9,65
CMP r3,r9
JMP[LT] @f64s_low_d
ADDI r3,r3,32
f64s_low_d:
RET
f64s_inf:
ADDI r4,r1,1
LDB r3,r4,0
CALL @f64s_lower
MOVI r9,110
CMP r3,r9
JMP[NE] @f64s_no_conv
ADDI r4,r1,2
LDB r3,r4,0
CALL @f64s_lower
MOVI r9,102
CMP r3,r9
JMP[NE] @f64s_no_conv
ADDI r4,r1,3
; optional "inity"
ADDI r5,r1,3
LDB r3,r5,0
CALL @f64s_lower
MOVI r9,105
CMP r3,r9
JMP[NE] @f64s_inf_done
ADDI r5,r1,4
LDB r3,r5,0
CALL @f64s_lower
MOVI r9,110
CMP r3,r9
JMP[NE] @f64s_inf_done
ADDI r5,r1,5
LDB r3,r5,0
CALL @f64s_lower
MOVI r9,105
CMP r3,r9
JMP[NE] @f64s_inf_done
ADDI r5,r1,6
LDB r3,r5,0
CALL @f64s_lower
MOVI r9,116
CMP r3,r9
JMP[NE] @f64s_inf_done
ADDI r5,r1,7
LDB r3,r5,0
CALL @f64s_lower
MOVI r9,121
CMP r3,r9
JMP[NE] @f64s_inf_done
ADDI r4,r1,8
f64s_inf_done:
ST r4,r0,#F64S_END
MOVI r1,0
LA r2,0x7FF00000
JMP @f64s_apply
f64s_nan:
ADDI r4,r1,1
LDB r3,r4,0
CALL @f64s_lower
MOVI r9,97
CMP r3,r9
JMP[NE] @f64s_no_conv
ADDI r4,r1,2
LDB r3,r4,0
CALL @f64s_lower
MOVI r9,110
CMP r3,r9
JMP[NE] @f64s_no_conv
ADDI r4,r1,3
LDB r3,r4,0
MOVI r9,40
CMP r3,r9
JMP[NE] @f64s_nan_done
f64s_nan_scan:
ADDI r4,r4,1
LDB r3,r4,0
CMP r3,r0
JMP[EQ] @f64s_nan_done
MOVI r9,41
CMP r3,r9
JMP[NE] @f64s_nan_scan
ADDI r4,r4,1
f64s_nan_done:
ST r4,r0,#F64S_END
MOVI r1,0
LA r2,0x7FF80000
f64s_apply:
LD r3,r0,#F64S_NEG
CMP r3,r0
JMP[EQ] @f64s_ret
LA r3,0x80000000
BOOL.14 r2,r2,r3
JMP @f64s_ret
f64s_no_conv:
LD r4,r0,#F64S_ORIG
ST r4,r0,#F64S_END
MOVI r1,0
MOVI r2,0
JMP @f64s_ret
f64s_hex:
ADDI r1,r1,2
f64s_hx_l:
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @f64s_hx_done
MOVI r9,46
CMP r2,r9
JMP[NE] @f64s_hx_digit
LD r3,r0,#F64S_FRAC
CMP r3,r0
JMP[NE] @f64s_hx_done
MOVI r3,1
ST r3,r0,#F64S_FRAC
ADDI r1,r1,1
JMP @f64s_hx_l
f64s_hx_digit:
MOVI r9,48
CMP r2,r9
JMP[LT] @f64s_hx_alpha
MOVI r9,58
CMP r2,r9
JMP[LT] @f64s_hx_dec
f64s_hx_alpha:
MOVI r9,32
BOOL.14 r4,r2,r9
MOVI r9,97
CMP r4,r9
JMP[LT] @f64s_hx_done
MOVI r9,103
CMP r4,r9
JMP[GE] @f64s_hx_done
ADDI r3,r4,-87
JMP @f64s_hx_have
f64s_hx_dec:
ADDI r3,r2,-48
f64s_hx_have:
MOVI r4,1
ST r4,r0,#F64S_ANY
LD r4,r0,#F64S_FRAC
CMP r4,r0
JMP[EQ] @f64s_hx_nofrac
LD r4,r0,#F64S_FRACD
ADD r4,r4,r13
ST r4,r0,#F64S_FRACD
f64s_hx_nofrac:
LD r4,r0,#F64S_SIG
CMP r4,r0
JMP[NE] @f64s_hx_sig
CMP r3,r0
JMP[NE] @f64s_hx_sig
ADDI r1,r1,1
JMP @f64s_hx_l
f64s_hx_sig:
MOVI r4,1
ST r4,r0,#F64S_SIG
LD r4,r0,#F64S_KEPT
MOVI r5,16
CMP r4,r5
JMP[GE] @f64s_hx_drop
; mant = mant*16 + digit (64-bit)
LD r5,r0,#F64S_M0
LD r7,r0,#F64S_M1
SHR r8,r5,28
SHL r5,r5,4
SHL r7,r7,4
BOOL.14 r7,r7,r8
ADD r5,r5,r3
CMP r5,r3
MOVI r8,0
MOVI[LT] r8,1
ADD r7,r7,r8
ST r5,r0,#F64S_M0
ST r7,r0,#F64S_M1
ADD r4,r4,r13
ST r4,r0,#F64S_KEPT
ADDI r1,r1,1
JMP @f64s_hx_l
f64s_hx_drop:
LD r5,r0,#F64S_DROP
CMP r5,r0
JMP[NE] @f64s_hx_drop_st
ST r3,r0,#F64S_FIRST
JMP @f64s_hx_drop_inc
f64s_hx_drop_st:
CMP r3,r0
JMP[EQ] @f64s_hx_drop_inc
MOVI r6,1
ST r6,r0,#F64S_STICK
f64s_hx_drop_inc:
ADD r5,r5,r13
ST r5,r0,#F64S_DROP
ADDI r1,r1,1
JMP @f64s_hx_l
f64s_hx_done:
LD r3,r0,#F64S_ANY
CMP r3,r0
JMP[NE] @f64s_hx_exp
; no hex digits: parse the leading 0 as a decimal
LD r1,r0,#F64S_PTR
JMP @f64s_digits
f64s_hx_exp:
ST r1,r0,#F64S_END
LDB r2,r1,0
MOVI r9,112
CMP r2,r9
JMP[EQ] @f64s_hx_pexp
MOVI r9,80
CMP r2,r9
JMP[NE] @f64s_hx_calc
f64s_hx_pexp:
ST r1,r0,#F64S_EPOS
ST r0,r0,#F64S_EDCNT
ADDI r1,r1,1
LDB r2,r1,0
MOVI r9,43
CMP r2,r9
JMP[EQ] @f64s_hx_pplus
MOVI r9,45
CMP r2,r9
JMP[NE] @f64s_hx_pdig
MOVI r3,0
SUB r3,r0,r13
ST r3,r0,#F64S_ESIGN
ADDI r1,r1,1
JMP @f64s_hx_pdig
f64s_hx_pplus:
ADDI r1,r1,1
f64s_hx_pdig:
LDB r2,r1,0
MOVI r9,48
CMP r2,r9
JMP[LT] @f64s_hx_pdone
MOVI r9,57
CMP r2,r9
JMP[GT] @f64s_hx_pdone
LD r3,r0,#F64S_EDIG
LA r4,100000
CMP r3,r4
JMP[GE] @f64s_hx_pnext
MOVI r9,10
MUL r3,r3,r9
ADDI r4,r2,-48
ADD r3,r3,r4
ST r3,r0,#F64S_EDIG
f64s_hx_pnext:
LD r3,r0,#F64S_EDCNT
ADD r3,r3,r13
ST r3,r0,#F64S_EDCNT
ADDI r1,r1,1
JMP @f64s_hx_pdig
f64s_hx_pdone:
LD r3,r0,#F64S_EDCNT
CMP r3,r0
JMP[EQ] @f64s_hx_prestore
ST r1,r0,#F64S_END
JMP @f64s_hx_calc
f64s_hx_prestore:
LD r1,r0,#F64S_EPOS
f64s_hx_calc:
; exp2 = 4*(drop - fraction hex digits) + p exponent
LD r3,r0,#F64S_DROP
LD r4,r0,#F64S_FRACD
SUB r3,r3,r4
SHL r3,r3,2
LD r4,r0,#F64S_EDIG
LD r5,r0,#F64S_ESIGN
CMPS r5,r0
JMP[GE] @f64s_hx_epos
SUB r4,r0,r4
f64s_hx_epos:
ADD r3,r3,r4
ST r3,r0,#F64S_EXP
LD r1,r0,#F64S_M0
LD r2,r0,#F64S_M1
CALL @f64_hex_pack
JMP @f64s_ret

f64s_digits:
LDB r2,r1,0
MOVI r9,48
CMP r2,r9
JMP[LT] @f64s_not_digit
MOVI r9,57
CMP r2,r9
JMP[GT] @f64s_not_digit
MOVI r3,1
ST r3,r0,#F64S_ANY
LD r3,r0,#F64S_FRAC
CMP r3,r0
JMP[EQ] @f64s_no_frac
LD r3,r0,#F64S_FRACD
ADD r3,r3,r13
ST r3,r0,#F64S_FRACD
f64s_no_frac:
LD r3,r0,#F64S_SIG
CMP r3,r0
JMP[NE] @f64s_sig
MOVI r9,48
CMP r2,r9
JMP[EQ] @f64s_next
f64s_sig:
MOVI r3,1
ST r3,r0,#F64S_SIG
LD r3,r0,#F64S_KEPT
MOVI r4,19
CMP r3,r4
JMP[GE] @f64s_drop
; mant = mant*10 + digit
ADDI r7,r2,-48
LD r3,r0,#F64S_M0
MOVI r9,10
MUL r4,r3,r9
MOVI r9,10
MULHU r5,r3,r9
ADD r6,r4,r7
CMP r6,r7
MOVI r8,0
MOVI[LT] r8,1
ADD r5,r5,r8
LD r3,r0,#F64S_M1
MOVI r9,10
MUL r3,r3,r9
ADD r5,r5,r3
ST r6,r0,#F64S_M0
ST r5,r0,#F64S_M1
LD r3,r0,#F64S_KEPT
ADD r3,r3,r13
ST r3,r0,#F64S_KEPT
JMP @f64s_next
f64s_drop:
LD r3,r0,#F64S_DROP
CMP r3,r0
JMP[NE] @f64s_drop_st
ST r2,r0,#F64S_FIRST
JMP @f64s_drop_inc
f64s_drop_st:
MOVI r9,48
CMP r2,r9
JMP[EQ] @f64s_drop_inc
MOVI r3,1
ST r3,r0,#F64S_STICK
f64s_drop_inc:
LD r3,r0,#F64S_DROP
ADD r3,r3,r13
ST r3,r0,#F64S_DROP
f64s_next:
ADDI r1,r1,1
JMP @f64s_digits
f64s_not_digit:
MOVI r9,46
CMP r2,r9
JMP[NE] @f64s_after
LD r3,r0,#F64S_FRAC
CMP r3,r0
JMP[NE] @f64s_after
MOVI r3,1
ST r3,r0,#F64S_FRAC
ADDI r1,r1,1
JMP @f64s_digits
f64s_after:
ST r1,r0,#F64S_END
LDB r2,r1,0
MOVI r9,101
CMP r2,r9
JMP[EQ] @f64s_exp
MOVI r9,69
CMP r2,r9
JMP[NE] @f64s_finish
f64s_exp:
ST r1,r0,#F64S_EPOS
ST r0,r0,#F64S_EDCNT
ADDI r1,r1,1
LDB r2,r1,0
MOVI r9,43
CMP r2,r9
JMP[EQ] @f64s_exp_plus
MOVI r9,45
CMP r2,r9
JMP[NE] @f64s_exp_digits
MOVI r3,0
SUB r3,r0,r13
ST r3,r0,#F64S_ESIGN
ADDI r1,r1,1
JMP @f64s_exp_digits
f64s_exp_plus:
ADDI r1,r1,1
f64s_exp_digits:
LDB r2,r1,0
MOVI r9,48
CMP r2,r9
JMP[LT] @f64s_exp_done
MOVI r9,57
CMP r2,r9
JMP[GT] @f64s_exp_done
LD r3,r0,#F64S_EDIG
LA r4,100000
CMP r3,r4
JMP[GE] @f64s_exp_next
MOVI r9,10
MUL r3,r3,r9
ADDI r4,r2,-48
ADD r3,r3,r4
ST r3,r0,#F64S_EDIG
f64s_exp_next:
LD r3,r0,#F64S_EDCNT
ADD r3,r3,r13
ST r3,r0,#F64S_EDCNT
ADDI r1,r1,1
JMP @f64s_exp_digits
f64s_exp_done:
LD r3,r0,#F64S_EDCNT
CMP r3,r0
JMP[EQ] @f64s_exp_restore
ST r1,r0,#F64S_END
JMP @f64s_finish
f64s_exp_restore:
LD r1,r0,#F64S_EPOS
f64s_finish:
LD r3,r0,#F64S_EDIG
LD r4,r0,#F64S_ESIGN
CMPS r4,r0
JMP[GE] @f64s_exp_pos
SUB r3,r0,r3
f64s_exp_pos:
ST r3,r0,#F64S_EXP
LD r3,r0,#F64S_ANY
CMP r3,r0
JMP[NE] @f64s_any
LD r3,r0,#F64S_ORIG
ST r3,r0,#F64S_END
MOVI r1,0
MOVI r2,0
JMP @f64s_ret
f64s_any:
LD r3,r0,#F64S_SIG
CMP r3,r0
JMP[NE] @f64s_signif
MOVI r1,0
MOVI r2,0
LD r3,r0,#F64S_NEG
CMP r3,r0
JMP[EQ] @f64s_ret
LA r2,0x80000000
JMP @f64s_ret
f64s_signif:
; round the 64-bit mantissa to nearest even
LD r3,r0,#F64S_FIRST
CMP r3,r0
JMP[EQ] @f64s_dexp
MOVI r9,53
CMP r3,r9
JMP[GT] @f64s_round
MOVI r9,53
CMP r3,r9
JMP[LT] @f64s_dexp
LD r3,r0,#F64S_STICK
CMP r3,r0
JMP[NE] @f64s_round
LD r3,r0,#F64S_M0
MOVI r4,1
BOOL.8 r3,r3,r4
CMP r3,r0
JMP[EQ] @f64s_dexp
f64s_round:
LD r3,r0,#F64S_M0
ADD r3,r3,r13
CMP r3,r0
MOVI r4,0
MOVI[EQ] r4,1
ST r3,r0,#F64S_M0
LD r3,r0,#F64S_M1
ADD r3,r3,r4
ST r3,r0,#F64S_M1
f64s_dexp:
LD r3,r0,#F64S_EXP
LD r4,r0,#F64S_FRACD
SUB r3,r3,r4
LD r4,r0,#F64S_DROP
ADD r3,r3,r4
ST r3,r0,#F64S_DEXP
LD r1,r0,#F64S_M0
LD r2,r0,#F64S_M1
CALL @f64_scale_pow10
; More than 19 significant digits were truncated.  Resolve the exact
; midpoint case against the full input rather than double-rounding.
LD r3,r0,#F64S_DROP
CMP r3,r0
JMP[EQ] @f64s_ret
CALL @fm_fix
JMP @f64s_ret
f64s_ret:
LD r3,r0,#F64S_END
LD r15,r0,#F64S_RET
RET

.include "f64_mid.nas"

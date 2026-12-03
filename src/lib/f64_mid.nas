; f64_mid.nas - exact decimal-vs-midpoint comparison for strtod.
;
; f64_parse keeps 19 significant decimal digits.  When more digits were
; dropped, the scaled candidate can sit on the wrong side of a binary64
; midpoint even though the exact input is exactly at that midpoint.  This
; module expands the exact midpoint between the candidate and its neighbour
; as decimal digits and compares the full input string against it.
;
; A finite binary64 is m * 2^e.  The midpoint above it is
; (2m+1) * 2^(e-1).  The midpoint digits are generated in base 10 by
; doubling the 54-bit integer (2m+1) bit by bit, then multiplying by 2 or 5
; the required number of times.  No 64-bit division is used.

.equ FM_CAND0   0xF0C40
.equ FM_CAND1   0xF0C41
.equ FM_SIGN    0xF0C42
.equ FM_M0      0xF0C43
.equ FM_M1      0xF0C44
.equ FM_E2      0xF0C45
.equ FM_K       0xF0C46
.equ FM_MIDLEN  0xF0C47
.equ FM_MIDINT  0xF0C48
.equ FM_MIDFRAC 0xF0C49
.equ FM_INLEN   0xF0C4A
.equ FM_ININT   0xF0C4B
.equ FM_INFRAC  0xF0C4C
.equ FM_INMORE  0xF0C4D
.equ FM_FACT    0xF0C4E
.equ FM_TIMES   0xF0C4F
.equ FM_PAIR0   0xF0C50
.equ FM_PAIR1   0xF0C51
.equ FM_PREV0   0xF0C52
.equ FM_PREV1   0xF0C53
.equ FM_NEXT0   0xF0C54
.equ FM_NEXT1   0xF0C55
.equ FM_RES0    0xF0C56
.equ FM_RES1    0xF0C57
.equ FM_I       0xF0C58
.equ FM_J       0xF0C59
.equ FM_CARRY   0xF0C5A
.equ FM_RETF    0xF0C5B
.equ FM_RETC    0xF0C60
.equ FM_RETG    0xF0C61
.equ FM_RETM    0xF0C62
.equ FM_LCMP    0xF0C5C
.equ FM_HCMP    0xF0C5D
.equ FM_A       0xF0C5E
.equ FM_B       0xF0C5F
.equ FM_BITS    0xF3A00
.equ FM_IN      0xF3200
.equ FM_TMP     0xF3600

; fm_fix: r1=lo r2=hi candidate bits from f64_scale_pow10.
fm_fix:
ST r15,r0,#FM_RETF
ST r1,r0,#FM_CAND0
ST r2,r0,#FM_CAND1
SHR r3,r2,31
ST r3,r0,#FM_SIGN
LA r3,0x7FFFFFFF
BOOL.8 r2,r2,r3
; inf/NaN and zero have no finite midpoint decision here
SHR r3,r2,20
MOVI r4,0x7FF
BOOL.8 r3,r3,r4
CMP r3,r4
JMP[EQ] @fm_ret_orig
BOOL.14 r4,r1,r2
CMP r4,r0
JMP[EQ] @fm_ret_orig
CALL @fm_collect
; ---- prev = candidate - 1 ----
LD r4,r0,#FM_CAND0
LD r5,r0,#FM_CAND1
CMP r4,r0
JMP[NE] @fm_prev_dec
LA r4,0xFFFFFFFF
SUB r5,r5,r13
ST r4,r0,#FM_PREV0
ST r5,r0,#FM_PREV1
JMP @fm_next
fm_prev_dec:
SUB r4,r4,r13
ST r4,r0,#FM_PREV0
ST r5,r0,#FM_PREV1
; ---- next = candidate + 1 ----
fm_next:
LD r4,r0,#FM_CAND0
LD r5,r0,#FM_CAND1
LA r6,0xFFFFFFFF
CMP r4,r6
JMP[EQ] @fm_next_carry
ADD r4,r4,r13
ST r4,r0,#FM_NEXT0
ST r5,r0,#FM_NEXT1
JMP @fm_upper_check
fm_next_carry:
MOVI r4,0
ADD r5,r5,r13
ST r4,r0,#FM_NEXT0
ST r5,r0,#FM_NEXT1
fm_upper_check:
; no finite upper midpoint above the largest finite value
LD r3,r0,#FM_NEXT1
SHR r4,r3,20
MOVI r5,0x7FF
BOOL.8 r4,r4,r5
CMP r4,r5
JMP[EQ] @fm_ret_orig
; ---- lower midpoint (prev, candidate) ----
LD r4,r0,#FM_PREV0
LD r5,r0,#FM_PREV1
BOOL.14 r6,r4,r5
CMP r6,r0
JMP[EQ] @fm_lower_zero
ST r4,r0,#FM_PAIR0
ST r5,r0,#FM_PAIR1
CALL @fm_gen
CALL @fm_cmp
ST r1,r0,#FM_LCMP
JMP @fm_upper
fm_lower_zero:
MOVI r1,1
ST r1,r0,#FM_LCMP
; ---- upper midpoint (candidate, next) ----
fm_upper:
LD r4,r0,#FM_CAND0
LD r5,r0,#FM_CAND1
ST r4,r0,#FM_PAIR0
ST r5,r0,#FM_PAIR1
CALL @fm_gen
CALL @fm_cmp
; choose: r1 = compare(input, upper midpoint)
LD r3,r0,#FM_LCMP
CMPS r3,r0
JMP[LT] @fm_pick_prev
CMPS r1,r0
JMP[LT] @fm_pick_cand
JMP[EQ] @fm_tie_hi
JMP @fm_pick_next
fm_tie_hi:
; tie candidate/next: choose the even significand
LD r1,r0,#FM_CAND0
LD r2,r0,#FM_CAND1
MOVI r3,1
BOOL.8 r3,r1,r3
CMP r3,r0
JMP[EQ] @fm_sign
JMP @fm_pick_next
fm_pick_prev:
LD r1,r0,#FM_PREV0
LD r2,r0,#FM_PREV1
JMP @fm_sign
fm_pick_cand:
; a lower tie also chooses the even significand
LD r3,r0,#FM_LCMP
CMP r3,r0
JMP[NE] @fm_pick_cand_plain
LD r1,r0,#FM_CAND0
MOVI r3,1
BOOL.8 r3,r1,r3
CMP r3,r0
JMP[NE] @fm_pick_prev
fm_pick_cand_plain:
LD r1,r0,#FM_CAND0
LD r2,r0,#FM_CAND1
JMP @fm_sign
fm_pick_next:
LD r1,r0,#FM_NEXT0
LD r2,r0,#FM_NEXT1
fm_sign:
ST r1,r0,#FM_RES0
ST r2,r0,#FM_RES1
LD r3,r0,#FM_SIGN
CMP r3,r0
JMP[EQ] @fm_ret_res
LA r3,0x80000000
BOOL.14 r2,r2,r3
fm_ret_res:
LD r1,r0,#FM_RES0
LD r2,r0,#FM_RES1
LD r15,r0,#FM_RETF
RET
fm_ret_orig:
LD r1,r0,#FM_CAND0
LD r2,r0,#FM_CAND1
LD r15,r0,#FM_RETF
RET

; fm_collect: scan F64S_ORIG..F64S_END into FM_IN (LSB first).
fm_collect:
ST r15,r0,#FM_RETC
ST r0,r0,#FM_INLEN
ST r0,r0,#FM_INMORE
ST r0,r0,#FM_A
LD r3,r0,#F64S_ORIG
LD r4,r0,#F64S_END
fm_c_l:
CMP r3,r4
JMP[GE] @fm_c_done
LDB r5,r3,0
MOVI r6,101
CMP r5,r6
JMP[EQ] @fm_c_done
MOVI r6,69
CMP r5,r6
JMP[EQ] @fm_c_done
MOVI r6,32
CMP r5,r6
JMP[EQ] @fm_c_next
MOVI r6,9
CMP r5,r6
JMP[EQ] @fm_c_next
MOVI r6,10
CMP r5,r6
JMP[EQ] @fm_c_next
MOVI r6,13
CMP r5,r6
JMP[EQ] @fm_c_next
MOVI r6,11
CMP r5,r6
JMP[EQ] @fm_c_next
MOVI r6,12
CMP r5,r6
JMP[EQ] @fm_c_next
MOVI r6,43
CMP r5,r6
JMP[EQ] @fm_c_next
MOVI r6,45
CMP r5,r6
JMP[EQ] @fm_c_next
MOVI r6,46
CMP r5,r6
JMP[EQ] @fm_c_next
MOVI r6,48
CMPS r5,r6
JMP[LT] @fm_c_next
MOVI r6,57
CMPS r5,r6
JMP[GT] @fm_c_next
ADDI r5,r5,-48
LD r6,r0,#FM_A
CMP r6,r0
JMP[NE] @fm_c_store
CMP r5,r0
JMP[EQ] @fm_c_next
MOVI r6,1
ST r6,r0,#FM_A
fm_c_store:
LD r6,r0,#FM_INLEN
MOVI r7,1024
CMP r6,r7
JMP[GE] @fm_c_extra
LA r8,#FM_IN
ADD r8,r8,r6
ST r5,r8,0
ADD r6,r6,r13
ST r6,r0,#FM_INLEN
JMP @fm_c_next
fm_c_extra:
CMP r5,r0
JMP[EQ] @fm_c_next
MOVI r6,1
ST r6,r0,#FM_INMORE
fm_c_next:
ADD r3,r3,r13
JMP @fm_c_l
fm_c_done:
LD r3,r0,#FM_INLEN
CMP r3,r0
JMP[EQ] @fm_c_empty
MOVI r4,0
SUB r5,r3,r13
LA r6,#FM_IN
fm_c_rev:
CMP r4,r5
JMP[GE] @fm_c_have
ADD r7,r6,r4
LD r8,r7,0
ADD r9,r6,r5
LD r10,r9,0
ST r10,r7,0
ST r8,r9,0
ADD r4,r4,r13
SUB r5,r5,r13
JMP @fm_c_rev
fm_c_have:
LD r3,r0,#F64S_FRACD
LD r4,r0,#F64S_EXP
SUB r3,r3,r4
ST r3,r0,#FM_INFRAC
LD r4,r0,#FM_INLEN
SUB r4,r4,r3
ST r4,r0,#FM_ININT
LD r15,r0,#FM_RETC
RET
fm_c_empty:
ST r0,r0,#FM_ININT
ST r0,r0,#FM_INFRAC
LD r15,r0,#FM_RETC
RET

; fm_decode: r1=lo r2=hi absolute bits -> FM_M0/M1, FM_E2.
fm_decode:
SHR r3,r2,20
MOVI r4,0x7FF
BOOL.8 r3,r3,r4
LA r4,0x000FFFFF
BOOL.8 r5,r2,r4
ST r1,r0,#FM_M0
ST r5,r0,#FM_M1
CMP r3,r0
JMP[EQ] @fm_dc_sub
LA r4,0x00100000
BOOL.14 r5,r5,r4
ST r5,r0,#FM_M1
ADDI r3,r3,-1075
ST r3,r0,#FM_E2
RET
fm_dc_sub:
MOVI r3,-1074
ST r3,r0,#FM_E2
RET

; fm_gen: FM_PAIR0/1 lower bits -> FM_TMP digits, FM_MIDLEN/INT/FRAC.
fm_gen:
ST r15,r0,#FM_RETG
LD r1,r0,#FM_PAIR0
LD r2,r0,#FM_PAIR1
CALL @fm_decode
LD r1,r0,#FM_M0
LD r2,r0,#FM_M1
BOOL.14 r3,r1,r2
CMP r3,r0
JMP[NE] @fm_g_nonzero
MOVI r1,1
MOVI r2,0
ST r1,r0,#FM_M0
ST r2,r0,#FM_M1
MOVI r3,-1075
ST r3,r0,#FM_E2
fm_g_nonzero:
; M64 = 2*m + 1
LD r1,r0,#FM_M0
LD r2,r0,#FM_M1
SHR r3,r1,31
SHL r1,r1,1
SHL r2,r2,1
BOOL.14 r2,r2,r3
ADD r1,r1,r13
CMP r1,r13
MOVI r3,0
MOVI[LT] r3,1
ADD r2,r2,r3
ST r1,r0,#FM_M0
ST r2,r0,#FM_M1
LD r3,r0,#FM_E2
SUB r3,r3,r13
ST r3,r0,#FM_K
; 54 bits, LSB first
ST r0,r0,#FM_I
fm_g_bits:
LD r3,r0,#FM_I
MOVI r4,54
CMP r3,r4
JMP[GE] @fm_g_bits_done
LD r1,r0,#FM_M0
LD r2,r0,#FM_M1
MOVI r4,1
BOOL.8 r4,r1,r4
LA r6,#FM_BITS
ADD r6,r6,r3
ST r4,r6,0
SHR r4,r1,1
SHR r5,r2,1
SHL r6,r2,31
BOOL.14 r4,r4,r6
ST r4,r0,#FM_M0
ST r5,r0,#FM_M1
LD r3,r0,#FM_I
ADD r3,r3,r13
ST r3,r0,#FM_I
JMP @fm_g_bits
fm_g_bits_done:
; decimal array = 0
LA r6,#FM_TMP
ST r0,r6,0
MOVI r3,1
ST r3,r0,#FM_MIDLEN
MOVI r3,53
ST r3,r0,#FM_I
fm_g_digit:
LD r3,r0,#FM_I
CMPS r3,r0
JMP[LT] @fm_g_digits_done
; double the digit array
ST r0,r0,#FM_J
ST r0,r0,#FM_CARRY
fm_g_dbl_l:
LD r4,r0,#FM_J
LD r5,r0,#FM_MIDLEN
CMP r4,r5
JMP[GE] @fm_g_dbl_done
LA r7,#FM_TMP
ADD r7,r7,r4
LD r8,r7,0
SHL r8,r8,1
LD r9,r0,#FM_CARRY
ADD r8,r8,r9
MOVI r9,10
DIVU r10,r8,r9
MODU r11,r8,r9
ST r11,r7,0
ST r10,r0,#FM_CARRY
ADD r4,r4,r13
ST r4,r0,#FM_J
JMP @fm_g_dbl_l
fm_g_dbl_done:
LD r6,r0,#FM_CARRY
CMP r6,r0
JMP[EQ] @fm_g_addbit
LD r4,r0,#FM_MIDLEN
LA r7,#FM_TMP
ADD r7,r7,r4
ST r6,r7,0
ADD r4,r4,r13
ST r4,r0,#FM_MIDLEN
fm_g_addbit:
LD r3,r0,#FM_I
LA r5,#FM_BITS
ADD r5,r5,r3
LD r6,r5,0
LA r7,#FM_TMP
LD r8,r7,0
ADD r8,r8,r6
ST r8,r7,0
LD r3,r0,#FM_I
SUB r3,r3,r13
ST r3,r0,#FM_I
JMP @fm_g_digit
fm_g_digits_done:
; apply binary exponent: K>=0 *2, K<0 *5
LD r3,r0,#FM_K
CMPS r3,r0
JMP[GE] @fm_g_pow2
MOVI r4,5
SUB r3,r0,r3
JMP @fm_g_pow
fm_g_pow2:
MOVI r4,2
fm_g_pow:
ST r4,r0,#FM_FACT
ST r3,r0,#FM_TIMES
fm_g_times:
LD r3,r0,#FM_TIMES
CMP r3,r0
JMP[EQ] @fm_g_done
ST r0,r0,#FM_J
ST r0,r0,#FM_CARRY
fm_g_mul_l:
LD r4,r0,#FM_J
LD r5,r0,#FM_MIDLEN
CMP r4,r5
JMP[GE] @fm_g_mul_done
LA r7,#FM_TMP
ADD r7,r7,r4
LD r8,r7,0
LD r9,r0,#FM_FACT
MUL r8,r8,r9
LD r9,r0,#FM_CARRY
ADD r8,r8,r9
MOVI r9,10
DIVU r10,r8,r9
MODU r11,r8,r9
ST r11,r7,0
ST r10,r0,#FM_CARRY
ADD r4,r4,r13
ST r4,r0,#FM_J
JMP @fm_g_mul_l
fm_g_mul_done:
LD r6,r0,#FM_CARRY
CMP r6,r0
JMP[EQ] @fm_g_tnext
LD r4,r0,#FM_MIDLEN
LA r7,#FM_TMP
ADD r7,r7,r4
ST r6,r7,0
ADD r4,r4,r13
ST r4,r0,#FM_MIDLEN
fm_g_tnext:
LD r3,r0,#FM_TIMES
SUB r3,r3,r13
ST r3,r0,#FM_TIMES
JMP @fm_g_times
fm_g_done:
LD r3,r0,#FM_K
CMPS r3,r0
JMP[GE] @fm_g_int
SUB r3,r0,r3
ST r3,r0,#FM_MIDFRAC
JMP @fm_g_setint
fm_g_int:
ST r0,r0,#FM_MIDFRAC
fm_g_setint:
LD r3,r0,#FM_MIDLEN
LD r4,r0,#FM_MIDFRAC
SUB r3,r3,r4
ST r3,r0,#FM_MIDINT
LD r15,r0,#FM_RETG
RET

; fm_cmp: compare FM_IN (input) with FM_TMP (midpoint), both LSB first.
fm_cmp:
ST r15,r0,#FM_RETM
LD r3,r0,#FM_ININT
LD r4,r0,#FM_MIDINT
CMPS r3,r4
JMP[EQ] @fm_cmp_same
JMP[GT] @fm_cmp_gt
MOVI r1,0
SUB r1,r1,r13
JMP @fm_cmp_ret
fm_cmp_gt:
MOVI r1,1
JMP @fm_cmp_ret
fm_cmp_same:
LD r5,r0,#FM_INFRAC
LD r6,r0,#FM_MIDFRAC
CMPS r5,r6
JMP[GE] @fm_cmp_max
ADD r5,r6,r0
fm_cmp_max:
SUB r7,r0,r5
LD r6,r0,#FM_ININT
SUB r6,r6,r13
fm_cmp_l:
CMPS r6,r7
JMP[LT] @fm_cmp_eq
; input index
ADD r8,r6,r0
LD r9,r0,#FM_INLEN
ADD r8,r8,r9
LD r9,r0,#FM_ININT
SUB r8,r8,r9
; midpoint index
ADD r9,r6,r0
LD r10,r0,#FM_MIDLEN
ADD r9,r9,r10
LD r10,r0,#FM_MIDINT
SUB r9,r9,r10
CALL @fm_digit_in
ST r3,r0,#FM_A
CALL @fm_digit_mid
ST r3,r0,#FM_B
LD r4,r0,#FM_A
LD r5,r0,#FM_B
CMPS r4,r5
JMP[GT] @fm_cmp_gt2
JMP[LT] @fm_cmp_lt2
SUB r6,r6,r13
JMP @fm_cmp_l
fm_cmp_gt2:
MOVI r1,1
JMP @fm_cmp_ret
fm_cmp_lt2:
MOVI r1,0
SUB r1,r1,r13
JMP @fm_cmp_ret
fm_cmp_eq:
LD r3,r0,#FM_INMORE
CMP r3,r0
JMP[EQ] @fm_cmp_zero
MOVI r1,1
JMP @fm_cmp_ret
fm_cmp_zero:
MOVI r1,0
fm_cmp_ret:
LD r15,r0,#FM_RETM
RET
; fm_digit_in: r8=index -> r3=digit or 0
fm_digit_in:
LD r3,r0,#FM_INLEN
CMPS r8,r0
JMP[LT] @fm_di_zero
CMPS r8,r3
JMP[GE] @fm_di_zero
LA r5,#FM_IN
ADD r5,r5,r8
LD r3,r5,0
RET
fm_di_zero:
MOVI r3,0
RET
; fm_digit_mid: r9=index -> r3=digit or 0
fm_digit_mid:
LD r3,r0,#FM_MIDLEN
CMPS r9,r0
JMP[LT] @fm_dm_zero
CMPS r9,r3
JMP[GE] @fm_dm_zero
LA r5,#FM_TMP
ADD r5,r5,r9
LD r3,r5,0
RET
fm_dm_zero:
MOVI r3,0
RET

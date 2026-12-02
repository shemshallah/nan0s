; f64_exact.nas - exact binary64 -> decimal expansion for %e/%f/%g.
;
; A finite binary64 is m * 2^e:
;   e >= 0 : the value is the integer m * 2^e
;   e <  0 : the value is m * 5^k / 10^k with k = -e
; We build m in base-1e8 limbs, multiply by 2 or 5 the required number of
; times, print the exact decimal digits, then round to the requested number
; of fraction digits (round-half-even, like the rest of the formatter).
;
; Buffers are LA-based and live above the NPAF cache, below the IR.  The
; small state words are direct LD/ST operands, so they stay in 0xF0xxx.

.equ FD_EX_MLO   0xF0D20
.equ FD_EX_MHI   0xF0D21
.equ FD_EX_E2    0xF0D22
.equ FD_EX_K     0xF0D23
.equ FD_EX_NLEN  0xF0D24
.equ FD_EX_FACT  0xF0D25
.equ FD_EX_LEN   0xF0D26
.equ FD_EX_I     0xF0D27
.equ FD_EX_Z     0xF0D28
.equ FD_EX_OFF   0xF0D2F
.equ FD_EX_Q     0xF0D29
.equ FD_EX_GUARD 0xF0D2A
.equ FD_EX_STICK 0xF0D2B
.equ FD_EX_RET   0xF0D2C
.equ FD_EX_RET2  0xF0D2D
.equ FD_EPREC   0xF0D32
.equ FD_EDOT    0xF0D33
.equ FD_ESTART  0xF0D34
.equ FD_EXP10   0xF0D35
.equ FD_EP      0xF0D36
.equ FD_EFLAG   0xF0D37
.equ FD_EAVAIL  0xF0D38
.equ FD_EGUARD  0xF0D39
.equ FD_ESTICK  0xF0D3A
.equ FD_EBLEN   0xF0D3B
.equ FD_RET8    0xF0D3C
.equ FD_EBUF    0xF3000
.equ FD_EX_CNT   0xF0D2E

.equ FD_LIMB     0xF2680
.equ FD_NBUF     0xF2800

; nf64_f_exact: r1=lo r2=hi; W_PF_PREC=fraction digits -> FD_BUF body
nf64_f_exact:
ST r15,r0,#FD_EX_RET
ST r0,r0,#FD_BLEN
; exponent and mantissa
LA r3,0x7FFFFFFF
BOOL.8 r2,r2,r3
SHR r3,r2,20
MOVI r4,0x7FF
BOOL.8 r3,r3,r4
LA r4,0x000FFFFF
BOOL.8 r5,r2,r4
ST r5,r0,#FD_EX_MHI
ST r1,r0,#FD_EX_MLO
CMP r3,r0
JMP[NE] @nfx_norm
; subnormal: m = fraction, e = -1074
MOVI r4,1074
ST r4,r0,#FD_EX_K
SUB r4,r0,r4
ST r4,r0,#FD_EX_E2
JMP @nfx_have
nfx_norm:
LA r4,0x100000
BOOL.14 r5,r5,r4
ST r5,r0,#FD_EX_MHI
ADDI r3,r3,-1075
ST r3,r0,#FD_EX_E2
CMPS r3,r0
JMP[GE] @nfx_pos
SUB r4,r0,r3
ST r4,r0,#FD_EX_K
JMP @nfx_have
nfx_pos:
ST r0,r0,#FD_EX_K
nfx_have:
; zero is the only value with an all-zero mantissa
LD r1,r0,#FD_EX_MLO
LD r2,r0,#FD_EX_MHI
BOOL.14 r3,r1,r2
CMP r3,r0
JMP[NE] @nfx_seed
MOVI r1,48
CALL @fd_putc
LD r4,r0,#FD_PREC
CMP r4,r0
JMP[NE] @nfx_zero_dot
LD r1,r0,#W_PF_FLAGS
MOVI r2,4
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @nfx_done
nfx_zero_dot:
MOVI r1,46
CALL @fd_putc
LD r4,r0,#FD_PREC
CMP r4,r0
JMP[EQ] @nfx_done
nfx_zero_l:
CMP r4,r0
JMP[EQ] @nfx_done
MOVI r1,48
CALL @fd_putc
SUB r4,r4,r13
JMP @nfx_zero_l

nfx_seed:
; m as decimal digits, then pack them into base-1e8 limbs from the right
LD r1,r0,#FD_EX_MLO
ST r1,r0,#W_LLD0
LD r1,r0,#FD_EX_MHI
ST r1,r0,#W_LLD1
MOVI r1,10
CALL @ll_fmt_base
ST r0,r0,#FD_EX_NLEN
LA r5,#LLFMT
ADD r5,r5,r2
nfx_seed_l:
CMP r2,r0
JMP[EQ] @nfx_mul
MOVI r7,8
CMP r2,r7
JMP[GE] @nfx_seed_c
ADD r7,r2,r0
nfx_seed_c:
SUB r8,r5,r7
MOVI r9,0
MOVI r10,0
nfx_seed_d:
CMP r10,r7
JMP[GE] @nfx_seed_s
LDB r11,r8,0
ADDI r11,r11,-48
MOVI r12,10
MUL r9,r9,r12
ADD r9,r9,r11
ADD r8,r8,r13
ADD r10,r10,r13
JMP @nfx_seed_d
nfx_seed_s:
LD r6,r0,#FD_EX_NLEN
LA r8,#FD_LIMB
ADD r8,r8,r6
ST r9,r8,0
ADD r6,r6,r13
ST r6,r0,#FD_EX_NLEN
SUB r5,r5,r7
SUB r2,r2,r7
JMP @nfx_seed_l

nfx_mul:
; e < 0: multiply by 5 exactly -e times
LD r4,r0,#FD_EX_K
CMP r4,r0
JMP[EQ] @nfx_mul_two
ST r4,r0,#FD_EX_CNT
nfx_five_l:
LD r4,r0,#FD_EX_CNT
CMP r4,r0
JMP[EQ] @nfx_dec
MOVI r1,5
CALL @fd_mul_small
LD r4,r0,#FD_EX_CNT
SUB r4,r4,r13
ST r4,r0,#FD_EX_CNT
JMP @nfx_five_l
nfx_mul_two:
; e >= 0: multiply by 2 exactly e times
LD r4,r0,#FD_EX_E2
ST r4,r0,#FD_EX_CNT
nfx_two_l:
LD r4,r0,#FD_EX_CNT
CMP r4,r0
JMP[EQ] @nfx_dec
MOVI r1,2
CALL @fd_mul_small
LD r4,r0,#FD_EX_CNT
SUB r4,r4,r13
ST r4,r0,#FD_EX_CNT
JMP @nfx_two_l

nfx_dec:
CALL @fd_to_dec
; OFF = L - k (signed); integer digits I = max(L-k, 0)
LD r1,r0,#FD_EX_LEN
LD r2,r0,#FD_EX_K
SUB r3,r1,r2
ST r3,r0,#FD_EX_OFF
CMPS r3,r0
JMP[LE] @nfx_short
ADD r4,r3,r0
ST r4,r0,#FD_EX_I
JMP @nfx_build
nfx_short:
ST r0,r0,#FD_EX_I
nfx_build:
LD r4,r0,#FD_EX_I
CMP r4,r0
JMP[EQ] @nfx_int_zero
MOVI r5,0
nfx_int_l:
CMP r5,r4
JMP[GE] @nfx_dot
LA r6,#FD_NBUF
ADD r6,r6,r5
LD r1,r6,0
CALL @fd_putc
ADD r5,r5,r13
JMP @nfx_int_l
nfx_int_zero:
MOVI r1,48
CALL @fd_putc
nfx_dot:
LD r4,r0,#FD_PREC
CMP r4,r0
JMP[NE] @nfx_dot_emit
LD r1,r0,#W_PF_FLAGS
MOVI r2,4
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @nfx_after_dot
nfx_dot_emit:
MOVI r1,46
CALL @fd_putc
nfx_after_dot:
LD r5,r0,#FD_EX_K
CMP r5,r0
JMP[NE] @nfx_have_k
; integer value: pad the requested fraction zeroes
LD r4,r0,#FD_PREC
JMP @nfx_pad
nfx_have_k:
LD r4,r0,#FD_PREC
CMP r5,r4
JMP[GE] @nfx_q_p
ADD r4,r5,r0
nfx_q_p:
ST r4,r0,#FD_EX_Q
MOVI r6,0
nfx_frac_l:
CMP r6,r4
JMP[GE] @nfx_after_q
LD r7,r0,#FD_EX_OFF
ADD r7,r7,r6
CMPS r7,r0
JMP[LT] @nfx_frac_zero
LD r8,r0,#FD_EX_LEN
CMP r7,r8
JMP[GE] @nfx_frac_zero
LA r9,#FD_NBUF
ADD r9,r9,r7
LD r1,r9,0
JMP @nfx_frac_p
nfx_frac_zero:
MOVI r1,48
nfx_frac_p:
CALL @fd_putc
ADD r6,r6,r13
JMP @nfx_frac_l
nfx_after_q:
LD r5,r0,#FD_EX_K
LD r4,r0,#FD_PREC
CMP r5,r4
JMP[LE] @nfx_pad_k
; k > p: round using fraction digit p and the remaining tail
LD r1,r0,#FD_PREC
LD r3,r0,#FD_EX_OFF
ADD r3,r3,r1
CMPS r3,r0
JMP[LT] @nfx_guard_zero
LD r4,r0,#FD_EX_LEN
CMP r3,r4
JMP[GE] @nfx_guard_zero
LA r5,#FD_NBUF
ADD r5,r5,r3
LD r2,r5,0
JMP @nfx_guard_have
nfx_guard_zero:
MOVI r2,48
nfx_guard_have:
ST r2,r0,#FD_EX_GUARD
ST r0,r0,#FD_EX_STICK
ADD r6,r1,r13
nfx_st_l:
LD r7,r0,#FD_EX_K
CMP r6,r7
JMP[GE] @nfx_st_done
LD r8,r0,#FD_EX_OFF
ADD r8,r8,r6
CMPS r8,r0
JMP[LT] @nfx_st_nx
LD r9,r0,#FD_EX_LEN
CMP r8,r9
JMP[GE] @nfx_st_nx
LA r10,#FD_NBUF
ADD r10,r10,r8
LD r9,r10,0
MOVI r10,48
CMP r9,r10
JMP[EQ] @nfx_st_nx
MOVI r9,1
ST r9,r0,#FD_EX_STICK
nfx_st_nx:
ADD r6,r6,r13
JMP @nfx_st_l
nfx_st_done:
LD r3,r0,#FD_EX_GUARD
MOVI r4,53
CMP r3,r4
JMP[GT] @nfx_up
JMP[LT] @nfx_done
LD r4,r0,#FD_EX_STICK
CMP r4,r0
JMP[NE] @nfx_up
; exact tie: round to even (skip a '#' point written at precision 0)
LD r5,r0,#FD_BLEN
nfx_even_l:
SUB r5,r5,r13
CMPS r5,r0
JMP[LT] @nfx_done
LA r6,#FD_BUF
ADD r6,r6,r5
LD r7,r6,0
MOVI r8,46
CMP r7,r8
JMP[EQ] @nfx_even_l
MOVI r8,1
BOOL.8 r7,r7,r8
CMP r7,r0
JMP[EQ] @nfx_done
nfx_up:
LD r5,r0,#FD_BLEN
nfx_up_l:
SUB r5,r5,r13
CMPS r5,r0
JMP[LT] @nfx_carry
LA r6,#FD_BUF
ADD r6,r6,r5
LD r7,r6,0
MOVI r8,46
CMP r7,r8
JMP[EQ] @nfx_up_l
MOVI r8,57
CMP r7,r8
JMP[NE] @nfx_inc
MOVI r8,48
ST r8,r6,0
JMP @nfx_up_l
nfx_inc:
ADDI r7,r7,1
ST r7,r6,0
JMP @nfx_done
nfx_carry:
LD r5,r0,#FD_BLEN
nfx_shift_l:
CMP r5,r0
JMP[EQ] @nfx_shift_d
SUB r5,r5,r13
LA r6,#FD_BUF
ADD r6,r6,r5
LD r7,r6,0
ADD r6,r6,r13
ST r7,r6,0
JMP @nfx_shift_l
nfx_shift_d:
LA r6,#FD_BUF
MOVI r7,49
ST r7,r6,0
LD r5,r0,#FD_BLEN
ADD r5,r5,r13
ST r5,r0,#FD_BLEN
JMP @nfx_done
nfx_pad_k:
SUB r4,r4,r5
nfx_pad:
CMP r4,r0
JMP[EQ] @nfx_done
MOVI r1,48
CALL @fd_putc
SUB r4,r4,r13
JMP @nfx_pad
nfx_done:
LD r3,r0,#FD_BLEN
LD r15,r0,#FD_EX_RET
RET


; nf64_e_exact: exact %e built from the exact %f digits.
; FD_PREC holds the requested fraction digits (0..1074).
nf64_e_exact:
ST r15,r0,#FD_RET8
ST r1,r0,#FD_LO
ST r2,r0,#FD_HI
LD r1,r0,#FD_PREC
ST r1,r0,#FD_EPREC
MOVI r1,1074
ST r1,r0,#FD_PREC
LD r1,r0,#FD_LO
LD r2,r0,#FD_HI
CALL @nf64_f_exact
; locate the decimal point
LA r4,#FD_BUF
MOVI r5,0
nex_dot:
LD r1,r4,0
MOVI r2,46
CMP r1,r2
JMP[EQ] @nex_dotd
ADD r4,r4,r13
ADD r5,r5,r13
JMP @nex_dot
nex_dotd:
ST r5,r0,#FD_EDOT
MOVI r6,0
nex_int:
CMP r6,r5
JMP[GE] @nex_frac
LA r4,#FD_BUF
ADD r4,r4,r6
LD r1,r4,0
MOVI r2,48
CMP r1,r2
JMP[NE] @nex_big
ADD r6,r6,r13
JMP @nex_int
nex_big:
MOVI r1,1
ST r1,r0,#FD_EFLAG
ST r0,r0,#FD_ESTART
LD r1,r0,#FD_EDOT
SUB r1,r1,r13
ST r1,r0,#FD_EXP10
LD r1,r0,#FD_BLEN
SUB r1,r1,r13
ST r1,r0,#FD_EAVAIL
JMP @nex_gather
nex_frac:
LD r6,r0,#FD_EDOT
ADD r6,r6,r13
nex_frac_l:
LD r7,r0,#FD_BLEN
CMP r6,r7
JMP[GE] @nex_zero
LA r4,#FD_BUF
ADD r4,r4,r6
LD r1,r4,0
MOVI r2,48
CMP r1,r2
JMP[NE] @nex_frac_f
ADD r6,r6,r13
JMP @nex_frac_l
nex_frac_f:
ST r0,r0,#FD_EFLAG
ST r6,r0,#FD_ESTART
LD r1,r0,#FD_EDOT
SUB r7,r6,r1
MOVI r1,0
SUB r1,r1,r7
ST r1,r0,#FD_EXP10
LD r1,r0,#FD_BLEN
SUB r1,r1,r6
ST r1,r0,#FD_EAVAIL
nex_gather:
LD r1,r0,#FD_EPREC
ADDI r1,r1,1
ST r1,r0,#FD_EP
MOVI r6,0
nex_gl:
LD r7,r0,#FD_EP
CMP r6,r7
JMP[GE] @nex_guard
ADD r1,r6,r0
CALL @nex_src
LA r4,#FD_EBUF
ADD r4,r4,r6
ST r1,r4,0
ADD r6,r6,r13
JMP @nex_gl
nex_guard:
LD r1,r0,#FD_EP
CALL @nex_src
ST r1,r0,#FD_EGUARD
ST r0,r0,#FD_ESTICK
LD r6,r0,#FD_EP
ADD r6,r6,r13
nex_sl:
LD r7,r0,#FD_EAVAIL
CMP r6,r7
JMP[GE] @nex_round
ADD r1,r6,r0
CALL @nex_src
MOVI r2,48
CMP r1,r2
JMP[EQ] @nex_sn
MOVI r1,1
ST r1,r0,#FD_ESTICK
nex_sn:
ADD r6,r6,r13
JMP @nex_sl
nex_round:
LD r1,r0,#FD_EGUARD
MOVI r2,53
CMP r1,r2
JMP[GT] @nex_up
JMP[LT] @nex_emit
LD r1,r0,#FD_ESTICK
CMP r1,r0
JMP[NE] @nex_up
LD r1,r0,#FD_EP
SUB r1,r1,r13
LA r4,#FD_EBUF
ADD r4,r4,r1
LD r1,r4,0
MOVI r2,1
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @nex_emit
nex_up:
LD r5,r0,#FD_EP
nex_upl:
SUB r5,r5,r13
CMPS r5,r0
JMP[LT] @nex_carry
LA r4,#FD_EBUF
ADD r4,r4,r5
LD r1,r4,0
MOVI r2,57
CMP r1,r2
JMP[NE] @nex_inc
MOVI r2,48
ST r2,r4,0
JMP @nex_upl
nex_inc:
ADDI r1,r1,1
ST r1,r4,0
JMP @nex_emit
nex_carry:
LA r4,#FD_EBUF
MOVI r1,49
ST r1,r4,0
MOVI r5,1
nex_clr:
LD r7,r0,#FD_EP
CMP r5,r7
JMP[GE] @nex_carry_x
LA r4,#FD_EBUF
ADD r4,r4,r5
MOVI r1,48
ST r1,r4,0
ADD r5,r5,r13
JMP @nex_clr
nex_carry_x:
LD r1,r0,#FD_EXP10
ADD r1,r1,r13
ST r1,r0,#FD_EXP10
nex_emit:
ST r0,r0,#FD_BLEN
LA r4,#FD_EBUF
LD r1,r4,0
CALL @fd_putc
LD r5,r0,#FD_EPREC
CMP r5,r0
JMP[NE] @nex_dot_e
LD r1,r0,#W_PF_FLAGS
MOVI r2,4
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @nex_exp
nex_dot_e:
MOVI r1,46
CALL @fd_putc
LD r5,r0,#FD_EPREC
CMP r5,r0
JMP[EQ] @nex_exp
LD r7,r0,#FD_EP
MOVI r6,1
nex_fl:
CMP r6,r7
JMP[GE] @nex_exp
LA r4,#FD_EBUF
ADD r4,r4,r6
LD r1,r4,0
CALL @fd_putc
ADD r6,r6,r13
JMP @nex_fl
nex_exp:
LD r1,r0,#W_PF_CASE
CMP r1,r0
JMP[NE] @nex_eup
MOVI r1,101
JMP @nex_ec
nex_eup:
MOVI r1,69
nex_ec:
CALL @fd_putc
LD r7,r0,#FD_EXP10
CMPS r7,r0
JMP[LT] @nex_neg
MOVI r1,43
CALL @fd_putc
JMP @nex_abs
nex_neg:
MOVI r1,45
CALL @fd_putc
SUB r7,r0,r7
nex_abs:
MOVI r8,100
CMP r7,r8
JMP[LT] @nex_two
DIVU r9,r7,r8
ADDI r1,r9,48
CALL @fd_putc
MUL r9,r9,r8
SUB r7,r7,r9
nex_two:
MOVI r8,10
DIVU r9,r7,r8
ADDI r1,r9,48
CALL @fd_putc
MUL r9,r9,r8
SUB r7,r7,r9
ADDI r1,r7,48
CALL @fd_putc
JMP @nex_done
nex_zero:
ST r0,r0,#FD_BLEN
MOVI r1,48
CALL @fd_putc
LD r5,r0,#FD_EPREC
CMP r5,r0
JMP[NE] @nex_zdot
LD r1,r0,#W_PF_FLAGS
MOVI r2,4
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @nex_zexp
nex_zdot:
MOVI r1,46
CALL @fd_putc
LD r5,r0,#FD_EPREC
CMP r5,r0
JMP[EQ] @nex_zexp
nex_zl:
CMP r5,r0
JMP[EQ] @nex_zexp
MOVI r1,48
CALL @fd_putc
SUB r5,r5,r13
JMP @nex_zl
nex_zexp:
LD r1,r0,#W_PF_CASE
CMP r1,r0
JMP[NE] @nex_zeup
MOVI r1,101
JMP @nex_zec
nex_zeup:
MOVI r1,69
nex_zec:
CALL @fd_putc
MOVI r1,43
CALL @fd_putc
MOVI r1,48
CALL @fd_putc
MOVI r1,48
CALL @fd_putc
nex_done:
LD r3,r0,#FD_BLEN
LD r15,r0,#FD_RET8
RET

nex_src:
; r1=significant digit index -> r1=char
LD r2,r0,#FD_EAVAIL
CMP r1,r2
JMP[GE] @nex_sz
LD r2,r0,#FD_EFLAG
CMP r2,r0
JMP[EQ] @nex_slt
LD r2,r0,#FD_EDOT
CMP r1,r2
JMP[LT] @nex_sidx
ADD r1,r1,r13
JMP @nex_sidx
nex_slt:
LD r2,r0,#FD_ESTART
ADD r1,r1,r2
nex_sidx:
LA r2,#FD_BUF
ADD r2,r2,r1
LD r1,r2,0
RET
nex_sz:
MOVI r1,48
RET

; fd_mul_small: r1=factor (2 or 5), in-place FD_LIMB *= factor
fd_mul_small:
ST r1,r0,#FD_EX_FACT
LD r3,r0,#FD_EX_NLEN
MOVI r4,0
MOVI r5,0
LA r6,#FD_LIMB
fms_l:
CMP r5,r3
JMP[GE] @fms_carry
LD r7,r6,0
LD r8,r0,#FD_EX_FACT
MUL r7,r7,r8
ADD r7,r7,r4
LA r8,100000000
MODU r9,r7,r8
DIVU r4,r7,r8
ST r9,r6,0
ADD r6,r6,r13
ADD r5,r5,r13
JMP @fms_l
fms_carry:
CMP r4,r0
JMP[EQ] @fms_done
LA r6,#FD_LIMB
ADD r6,r6,r3
ST r4,r6,0
ADD r3,r3,r13
ST r3,r0,#FD_EX_NLEN
fms_done:
RET

; fd_to_dec: FD_LIMB -> ASCII digits in FD_NBUF, length FD_EX_LEN
fd_to_dec:
ST r15,r0,#FD_EX_RET2
LA r7,#FD_NBUF
LD r3,r0,#FD_EX_NLEN
SUB r4,r3,r13
LA r5,#FD_LIMB
ADD r5,r5,r4
LD r6,r5,0
LA r8,10000000
fdt_find:
CMP r8,r13
JMP[EQ] @fdt_top
CMP r6,r8
JMP[GE] @fdt_top
MOVI r10,10
DIVU r8,r8,r10
JMP @fdt_find
fdt_top:
DIVU r9,r6,r8
ADDI r10,r9,48
ST r10,r7,0
ADD r7,r7,r13
MUL r9,r9,r8
SUB r6,r6,r9
MOVI r10,10
DIVU r8,r8,r10
CMP r8,r0
JMP[NE] @fdt_top
fdt_ll:
SUB r4,r4,r13
CMPS r4,r0
JMP[LT] @fdt_done
LA r5,#FD_LIMB
ADD r5,r5,r4
LD r6,r5,0
LA r8,10000000
MOVI r11,8
fdt_ld:
DIVU r9,r6,r8
ADDI r10,r9,48
ST r10,r7,0
ADD r7,r7,r13
MUL r9,r9,r8
SUB r6,r6,r9
MOVI r10,10
DIVU r8,r8,r10
SUB r11,r11,r13
CMP r11,r0
JMP[NE] @fdt_ld
JMP @fdt_ll
fdt_done:
LA r5,#FD_NBUF
SUB r7,r7,r5
ST r7,r0,#FD_EX_LEN
LD r15,r0,#FD_EX_RET2
RET

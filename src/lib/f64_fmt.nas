; f64_fmt.nas - binary64 decimal formatting (ABI64 phase 6).
;
; f64_dtoa (in f64_parse.nas) produces a correctly rounded 18-digit
; prefix D and decimal exponent X.  This file turns D/X into %e, %f and
; %g text.  %g chooses the style after rounding, and '#' keeps the point
; and trailing zeroes.  Digits past the 18-digit window are zero-filled;
; exact expansion beyond that window is a later step.  The body is built
; one character per word in FD_BUF so width padding can use the existing
; printf helpers.
; The body can hold a large %f integer part plus 64 fraction digits.
; FD_BUF/FD_DIG are LA-based and live above the NPAF cache (ends
; 0xF1A80), below the IR.  The scalars are direct LD/ST operands,
; so they must stay in the LDS/STS window at 0xF0xxx.
.equ FD_BUF    0xF2000
.equ FD_DIG    0xF2400
.equ FD_X      0xF0D00
.equ FD_SIGN   0xF0D01
.equ FD_SPEC   0xF0D02
.equ FD_BLEN   0xF0D03
.equ FD_RET1   0xF0D04
.equ FD_RET2   0xF0D05
.equ FD_RET3   0xF0D06
.equ FD_RET4   0xF0D07
.equ FD_RET5   0xF0D08
.equ FD_PREC   0xF0D09
.equ FD_TMP    0xF0D0A
.equ FD_DLO    0xF0D0B
.equ FD_DHI    0xF0D0C
.equ FD_LO     0xF0D0D
.equ FD_HI     0xF0D0E
.equ FD_CUT    0xF0D0F
.equ FD_RET6   0xF0D10
.equ FD_RET7   0xF0D11
.equ FD_P      0xF0D12

; fd_putc: r1=char -> append to FD_BUF
fd_putc:
LD r2,r0,#FD_BLEN
LA r3,#FD_BUF
ADD r3,r3,r2
ST r1,r3,0
ADD r2,r2,r13
ST r2,r0,#FD_BLEN
RET

; nf64_prepare: r1=lo r2=hi -> FD_SIGN, FD_DIG[0..17], FD_X, FD_SPEC
; spec 0 = finite, 1 = inf, 2 = nan.
nf64_prepare:
ST r15,r0,#FD_RET2
ST r1,r0,#FD_LO
ST r2,r0,#FD_HI
SHR r3,r2,31
ST r3,r0,#FD_SIGN
LA r4,0x7FFFFFFF
BOOL.8 r2,r2,r4
; exponent and fraction
SHR r3,r2,20
MOVI r4,0x7FF
BOOL.8 r3,r3,r4
LA r4,0x000FFFFF
BOOL.8 r5,r2,r4
MOVI r6,0x7FF
CMP r3,r6
JMP[EQ] @nfp_special
CMP r3,r0
JMP[NE] @nfp_finite
; E==0: only an all-zero fraction is the value zero
LD r1,r0,#FD_LO
BOOL.14 r6,r1,r5
CMP r6,r0
JMP[NE] @nfp_finite
ST r0,r0,#FD_SPEC
ST r0,r0,#FD_X
LA r4,#FD_DIG
MOVI r5,18
MOVI r6,48
nfp_zl:
ST r6,r4,0
ADD r4,r4,r13
SUB r5,r5,r13
CMP r5,r0
JMP[NE] @nfp_zl
JMP @nfp_done
nfp_special:
LD r1,r0,#FD_LO
BOOL.14 r6,r1,r5
CMP r6,r0
JMP[NE] @nfp_nan
MOVI r1,1
ST r1,r0,#FD_SPEC
JMP @nfp_done
nfp_nan:
MOVI r1,2
ST r1,r0,#FD_SPEC
JMP @nfp_done
nfp_finite:
ST r0,r0,#FD_SPEC
LD r1,r0,#FD_LO
CALL @f64_dtoa
ST r1,r0,#FD_DLO
ST r2,r0,#FD_DHI
ST r3,r0,#FD_X
ST r1,r0,#W_LLD0
ST r2,r0,#W_LLD1
MOVI r1,10
CALL @ll_fmt_base
; r2=length, digits at LLFMT; copy with leading zeroes
LA r5,#LLFMT
LA r6,#FD_DIG
MOVI r7,18
SUB r7,r7,r2
nfp_zl2:
CMP r7,r0
JMP[EQ] @nfp_cp
MOVI r3,48
ST r3,r6,0
ADD r6,r6,r13
SUB r7,r7,r13
JMP @nfp_zl2
nfp_cp:
CMP r2,r0
JMP[EQ] @nfp_done
LDB r3,r5,0
ST r3,r6,0
ADD r5,r5,r13
ADD r6,r6,r13
SUB r2,r2,r13
JMP @nfp_cp
nfp_done:
LD r15,r0,#FD_RET2
RET

; nf64_round: r1=significant digits (1..18) -> round FD_DIG/FD_X
nf64_round:
ST r15,r0,#FD_RET3
MOVI r2,18
CMP r1,r2
JMP[GE] @nfr_done
; rest = any digit after the guard
MOVI r3,0
ADD r4,r1,r13
nfr_rest:
MOVI r5,18
CMP r4,r5
JMP[GE] @nfr_guard
LA r6,#FD_DIG
ADD r6,r6,r4
LD r5,r6,0
MOVI r7,48
CMP r5,r7
JMP[EQ] @nfr_rn
MOVI r3,1
nfr_rn:
ADD r4,r4,r13
JMP @nfr_rest
nfr_guard:
LA r6,#FD_DIG
ADD r6,r6,r1
LD r4,r6,0
MOVI r5,53
CMP r4,r5
JMP[GT] @nfr_up
JMP[LT] @nfr_down
CMP r3,r0
JMP[NE] @nfr_up
; tie: round to even
ADD r4,r1,r0
SUB r4,r4,r13
LA r6,#FD_DIG
ADD r6,r6,r4
LD r4,r6,0
MOVI r5,1
BOOL.8 r4,r4,r5
CMP r4,r0
JMP[EQ] @nfr_down
nfr_up:
SUB r4,r1,r13
nfr_upl:
CMPS r4,r0
JMP[LT] @nfr_carry
LA r6,#FD_DIG
ADD r6,r6,r4
LD r5,r6,0
MOVI r7,57
CMP r5,r7
JMP[NE] @nfr_inc
MOVI r7,48
ST r7,r6,0
SUB r4,r4,r13
JMP @nfr_upl
nfr_inc:
ADDI r5,r5,1
ST r5,r6,0
JMP @nfr_zero
nfr_carry:
LA r6,#FD_DIG
MOVI r7,49
ST r7,r6,0
LD r7,r0,#FD_X
ADD r7,r7,r13
ST r7,r0,#FD_X
nfr_zero:
; clear digits from r1 to 17
LA r6,#FD_DIG
ADD r6,r6,r1
MOVI r7,18
nfr_zl:
CMP r1,r7
JMP[GE] @nfr_done
MOVI r5,48
ST r5,r6,0
ADD r6,r6,r13
ADD r1,r1,r13
JMP @nfr_zl
nfr_down:
LA r6,#FD_DIG
ADD r6,r6,r1
MOVI r7,18
nfr_dl:
CMP r1,r7
JMP[GE] @nfr_done
MOVI r5,48
ST r5,r6,0
ADD r6,r6,r13
ADD r1,r1,r13
JMP @nfr_dl
nfr_done:
LD r15,r0,#FD_RET3
RET

; nf64_e: format the pair in FD_LO/FD_HI as %e; sets W_PF_LEN/W_PF_NEG
nf64_e:
ST r15,r0,#FD_RET1
ST r1,r0,#FD_LO
ST r2,r0,#FD_HI
ST r0,r0,#FD_BLEN
CALL @nf64_prepare
LD r3,r0,#FD_SPEC
CMP r3,r0
JMP[EQ] @nfe_finite
; inf / nan (upper case for %E)
LD r5,r0,#W_PF_CASE
LD r3,r0,#FD_SPEC
MOVI r4,1
CMP r3,r4
JMP[NE] @nfe_nan
MOVI r1,105
CMP r5,r0
JMP[EQ] @nfe_inf_l
MOVI r1,73
nfe_inf_l:
CALL @fd_putc
MOVI r1,110
CMP r5,r0
JMP[EQ] @nfe_inf_n
MOVI r1,78
nfe_inf_n:
CALL @fd_putc
MOVI r1,102
CMP r5,r0
JMP[EQ] @nfe_inf_f
MOVI r1,70
nfe_inf_f:
CALL @fd_putc
JMP @nfe_special_done
nfe_nan:
MOVI r1,110
CMP r5,r0
JMP[EQ] @nfe_nan_a
MOVI r1,78
nfe_nan_a:
CALL @fd_putc
MOVI r1,97
CMP r5,r0
JMP[EQ] @nfe_nan_n
MOVI r1,65
nfe_nan_n:
CALL @fd_putc
MOVI r1,110
CMP r5,r0
JMP[EQ] @nfe_nan_m
MOVI r1,78
nfe_nan_m:
CALL @fd_putc
nfe_special_done:
LD r1,r0,#FD_BLEN
LD r2,r0,#FD_SIGN
ADD r1,r1,r2
ST r1,r0,#W_PF_LEN
LD r1,r0,#FD_SIGN
ST r1,r0,#W_PF_NEG
JMP @nfe_ret
nfe_finite:
; precision: -1 -> 6, cap 64
LD r1,r0,#W_PF_PREC
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[NE] @nfe_p0
MOVI r1,6
nfe_p0:
MOVI r2,64
CMP r1,r2
JMP[LE] @nfe_p1
ADD r1,r2,r0
nfe_p1:
ST r1,r0,#FD_PREC
; round to p+1 significant digits, capped at 18
ADDI r2,r1,1
MOVI r3,18
CMP r2,r3
JMP[LE] @nfe_round
ADD r2,r3,r0
nfe_round:
ADD r1,r2,r0
CALL @nf64_round
; body: digit, .fraction, e, sign, exponent
LA r4,#FD_DIG
LD r1,r4,0
CALL @fd_putc
LD r1,r0,#FD_PREC
CMP r1,r0
JMP[NE] @nfe_dot
; precision 0 still needs the point under '#'
LD r1,r0,#W_PF_FLAGS
MOVI r2,4
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @nfe_exp
nfe_dot:
MOVI r1,46
CALL @fd_putc
LD r8,r0,#FD_PREC
CMP r8,r0
JMP[EQ] @nfe_exp
MOVI r7,1
nfe_fl:
CMP r7,r8
JMP[GT] @nfe_exp
MOVI r4,18
CMP r7,r4
JMP[GE] @nfe_fz
LA r4,#FD_DIG
ADD r4,r4,r7
LD r1,r4,0
JMP @nfe_fp
nfe_fz:
MOVI r1,48
nfe_fp:
CALL @fd_putc
ADD r7,r7,r13
JMP @nfe_fl
nfe_exp:
LD r1,r0,#W_PF_CASE
CMP r1,r0
JMP[NE] @nfe_eup
MOVI r1,101
JMP @nfe_ec
nfe_eup:
MOVI r1,69
nfe_ec:
CALL @fd_putc
LD r7,r0,#FD_X
CMPS r7,r0
JMP[LT] @nfe_negx
MOVI r1,43
CALL @fd_putc
JMP @nfe_absx
nfe_negx:
MOVI r1,45
CALL @fd_putc
SUB r7,r0,r7
nfe_absx:
; abs X in r7, at most 324
MOVI r8,100
CMP r7,r8
JMP[LT] @nfe_two
DIVU r9,r7,r8
ADDI r1,r9,48
CALL @fd_putc
MUL r9,r9,r8
SUB r7,r7,r9
nfe_two:
MOVI r8,10
DIVU r9,r7,r8
ADDI r1,r9,48
CALL @fd_putc
MUL r9,r9,r8
SUB r7,r7,r9
ADDI r1,r7,48
CALL @fd_putc
LD r1,r0,#FD_BLEN
LD r2,r0,#FD_SIGN
ADD r1,r1,r2
ST r1,r0,#W_PF_LEN
LD r1,r0,#FD_SIGN
ST r1,r0,#W_PF_NEG
nfe_ret:
LD r3,r0,#W_PF_LEN
LD r15,r0,#FD_RET1
RET


; nf64_f: format the pair as %f; sets W_PF_LEN/W_PF_NEG
nf64_f:
ST r15,r0,#FD_RET6
ST r1,r0,#FD_LO
ST r2,r0,#FD_HI
ST r0,r0,#FD_BLEN
CALL @nf64_prepare
LD r3,r0,#FD_SPEC
CMP r3,r0
JMP[EQ] @nff_finite
LD r5,r0,#W_PF_CASE
LD r3,r0,#FD_SPEC
MOVI r4,1
CMP r3,r4
JMP[NE] @nff_nan
MOVI r1,105
CMP r5,r0
JMP[EQ] @nff_inf_i
MOVI r1,73
nff_inf_i:
CALL @fd_putc
MOVI r1,110
CMP r5,r0
JMP[EQ] @nff_inf_n
MOVI r1,78
nff_inf_n:
CALL @fd_putc
MOVI r1,102
CMP r5,r0
JMP[EQ] @nff_inf_f
MOVI r1,70
nff_inf_f:
CALL @fd_putc
JMP @nff_special_done
nff_nan:
MOVI r1,110
CMP r5,r0
JMP[EQ] @nff_nan_a
MOVI r1,78
nff_nan_a:
CALL @fd_putc
MOVI r1,97
CMP r5,r0
JMP[EQ] @nff_nan_n
MOVI r1,65
nff_nan_n:
CALL @fd_putc
MOVI r1,110
CMP r5,r0
JMP[EQ] @nff_nan_m
MOVI r1,78
nff_nan_m:
CALL @fd_putc
nff_special_done:
LD r1,r0,#FD_BLEN
LD r2,r0,#FD_SIGN
ADD r1,r1,r2
ST r1,r0,#W_PF_LEN
LD r1,r0,#FD_SIGN
ST r1,r0,#W_PF_NEG
JMP @nff_ret
nff_finite:
LD r1,r0,#W_PF_PREC
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[NE] @nff_p0
MOVI r1,6
nff_p0:
MOVI r2,64
CMP r1,r2
JMP[LE] @nff_p1
ADD r1,r2,r0
nff_p1:
ST r1,r0,#FD_PREC
LD r2,r0,#FD_X
ADDI r2,r2,1
ST r2,r0,#FD_P
ADD r3,r2,r1
ST r3,r0,#FD_CUT
CMPS r3,r0
JMP[LT] @nff_zero
JMP[EQ] @nff_half
; C >= 1: round to min(C,18) significant digits
MOVI r4,18
CMP r3,r4
JMP[LE] @nff_round
ADD r3,r4,r0
nff_round:
ADD r1,r3,r0
CALL @nf64_round
LD r2,r0,#FD_X
ADDI r2,r2,1
ST r2,r0,#FD_P
JMP @nff_build
nff_half:
; C == 0: round up only when the first digit is >5, or =5 with a tail
LA r4,#FD_DIG
LD r5,r4,0
MOVI r6,53
CMP r5,r6
JMP[GT] @nff_carry
JMP[LT] @nff_zero
MOVI r7,1
MOVI r8,18
nff_hr:
CMP r7,r8
JMP[GE] @nff_zero
ADD r4,r4,r13
LD r5,r4,0
MOVI r6,48
CMP r5,r6
JMP[NE] @nff_carry
ADD r7,r7,r13
JMP @nff_hr
nff_carry:
LA r4,#FD_DIG
MOVI r5,18
MOVI r6,48
nff_cz:
ST r6,r4,0
ADD r4,r4,r13
SUB r5,r5,r13
CMP r5,r0
JMP[NE] @nff_cz
MOVI r5,49
LA r4,#FD_DIG
ST r5,r4,0
LD r1,r0,#FD_PREC
SUB r1,r0,r1
ST r1,r0,#FD_X
JMP @nff_recompute
nff_zero:
LA r4,#FD_DIG
MOVI r5,18
MOVI r6,48
nff_zz:
ST r6,r4,0
ADD r4,r4,r13
SUB r5,r5,r13
CMP r5,r0
JMP[NE] @nff_zz
LD r1,r0,#FD_PREC
SUB r1,r0,r1
ST r1,r0,#FD_X
nff_recompute:
LD r2,r0,#FD_X
ADDI r2,r2,1
ST r2,r0,#FD_P
nff_build:
; integer part
LD r2,r0,#FD_P
CMPS r2,r0
JMP[GT] @nff_int
MOVI r1,48
CALL @fd_putc
JMP @nff_dot
nff_int:
LD r8,r0,#FD_P
MOVI r7,0
nff_il:
CMP r7,r8
JMP[GE] @nff_dot
MOVI r9,18
CMP r7,r9
JMP[GE] @nff_iz
LA r4,#FD_DIG
ADD r4,r4,r7
LD r1,r4,0
JMP @nff_ip
nff_iz:
MOVI r1,48
nff_ip:
CALL @fd_putc
ADD r7,r7,r13
JMP @nff_il
nff_dot:
LD r8,r0,#FD_PREC
CMP r8,r0
JMP[NE] @nff_dotp
; precision 0 still needs the point under '#'
LD r1,r0,#W_PF_FLAGS
MOVI r2,4
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @nff_done
MOVI r1,46
CALL @fd_putc
JMP @nff_done
nff_dotp:
MOVI r1,46
CALL @fd_putc
MOVI r7,0
LD r11,r0,#FD_P
CMPS r11,r0
JMP[LE] @nff_fracz
; fraction after a non-empty integer part
nff_fl:
CMP r7,r8
JMP[GE] @nff_done
ADD r9,r11,r7
MOVI r10,18
CMP r9,r10
JMP[GE] @nff_fz
LA r4,#FD_DIG
ADD r4,r4,r9
LD r1,r4,0
JMP @nff_fp
nff_fz:
MOVI r1,48
nff_fp:
CALL @fd_putc
ADD r7,r7,r13
JMP @nff_fl
nff_fracz:
; leading zeroes before the first significant digit
SUB r9,r0,r11
nff_fzl:
CMP r7,r8
JMP[GE] @nff_done
CMP r7,r9
JMP[GE] @nff_fsig
MOVI r1,48
JMP @nff_fzp
nff_fsig:
SUB r10,r7,r9
MOVI r11,18
CMP r10,r11
JMP[GE] @nff_fzs
LA r4,#FD_DIG
ADD r4,r4,r10
LD r1,r4,0
JMP @nff_fzp
nff_fzs:
MOVI r1,48
nff_fzp:
CALL @fd_putc
ADD r7,r7,r13
JMP @nff_fzl
nff_done:
LD r1,r0,#FD_BLEN
LD r2,r0,#FD_SIGN
ADD r1,r1,r2
ST r1,r0,#W_PF_LEN
LD r1,r0,#FD_SIGN
ST r1,r0,#W_PF_NEG
nff_ret:
LD r3,r0,#W_PF_LEN
LD r15,r0,#FD_RET6
RET


; nf64_gstrip: remove trailing fraction zeroes and a bare decimal point
nf64_gstrip:
ST r15,r0,#FD_RET5
LD r1,r0,#W_PF_FLAGS
MOVI r2,4
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[NE] @nfg_done
; find '.' and 'e'
LA r4,#FD_BUF
MOVI r5,0
MOVI r6,0
LD r7,r0,#FD_BLEN
nfg_scan:
CMP r5,r7
JMP[GE] @nfg_scand
LD r1,r4,0
MOVI r2,46
CMP r1,r2
JMP[NE] @nfg_ne
CMP r6,r0
JMP[NE] @nfg_nx
ADD r6,r5,r0
JMP @nfg_nx
nfg_ne:
MOVI r2,101
CMP r1,r2
JMP[EQ] @nfg_found
MOVI r2,69
CMP r1,r2
JMP[EQ] @nfg_found
nfg_nx:
ADD r4,r4,r13
ADD r5,r5,r13
JMP @nfg_scan
nfg_found:
ADD r7,r5,r0
nfg_scand:
CMP r6,r0
JMP[EQ] @nfg_done
; trim zeroes before the exponent/end
SUB r5,r7,r13
nfg_trim:
CMP r5,r6
JMP[LE] @nfg_nofrac
LA r4,#FD_BUF
ADD r4,r4,r5
LD r1,r4,0
MOVI r2,48
CMP r1,r2
JMP[NE] @nfg_keep
SUB r5,r5,r13
JMP @nfg_trim
nfg_nofrac:
ADD r5,r6,r0
nfg_keep:
; new end = r5+1, unless it is the dot itself
CMP r5,r6
JMP[NE] @nfg_kept
ADD r5,r6,r0
JMP @nfg_shift
nfg_kept:
ADD r5,r5,r13
nfg_shift:
; move [r7, BLEN) to r5
LD r8,r0,#FD_BLEN
SUB r9,r8,r7
MOVI r10,0
nfg_shl:
CMP r10,r9
JMP[GE] @nfg_shd
LA r4,#FD_BUF
ADD r4,r4,r7
ADD r4,r4,r10
LD r1,r4,0
LA r3,#FD_BUF
ADD r3,r3,r5
ADD r3,r3,r10
ST r1,r3,0
ADD r10,r10,r13
JMP @nfg_shl
nfg_shd:
ADD r5,r5,r9
ST r5,r0,#FD_BLEN
LD r1,r0,#W_PF_NEG
ADD r5,r5,r1
ST r5,r0,#W_PF_LEN
nfg_done:
LD r15,r0,#FD_RET5
RET

; nf64_g: choose %e or %f, then strip trailing zeroes
nf64_g:
ST r15,r0,#FD_RET7
ST r1,r0,#FD_LO
ST r2,r0,#FD_HI
ST r0,r0,#FD_BLEN
CALL @nf64_prepare
LD r1,r0,#W_PF_PREC
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[NE] @nfg_p0
MOVI r1,6
nfg_p0:
CMP r1,r0
JMP[NE] @nfg_p1
MOVI r1,1
nfg_p1:
MOVI r2,18
CMP r1,r2
JMP[LE] @nfg_p2
ADD r1,r2,r0
nfg_p2:
ST r1,r0,#FD_PREC
; Round first, because the rounded exponent decides %e vs %f style.
ADD r1,r1,r0
CALL @nf64_round
LD r2,r0,#FD_X
LA r3,0xFFFFFFFC
CMPS r2,r3
JMP[LT] @nfg_e
LD r1,r0,#FD_PREC
CMPS r2,r1
JMP[GE] @nfg_e
; fixed form: p = P-1-X
SUB r3,r1,r13
SUB r3,r3,r2
CMPS r3,r0
JMP[GE] @nfg_fp
MOVI r3,0
nfg_fp:
ST r3,r0,#W_PF_PREC
LD r1,r0,#FD_LO
LD r2,r0,#FD_HI
CALL @nf64_f
JMP @nfg_strip
nfg_e:
LD r1,r0,#FD_PREC
SUB r3,r1,r13
ST r3,r0,#W_PF_PREC
LD r1,r0,#FD_LO
LD r2,r0,#FD_HI
CALL @nf64_e
nfg_strip:
CALL @nf64_gstrip
LD r3,r0,#W_PF_LEN
LD r15,r0,#FD_RET7
RET

; nf64_emit: sign (if W_PF_NEG) then the FD_BUF body
nf64_emit:
ST r15,r0,#FD_RET4
LD r1,r0,#W_PF_NEG
CMP r1,r0
JMP[EQ] @nfe_b
MOVI r1,45
CALL @ncc_putc
nfe_b:
LA r4,#FD_BUF
LD r5,r0,#FD_BLEN
nfe_bl:
CMP r5,r0
JMP[EQ] @nfe_ed
LD r1,r4,0
ST r4,r0,#FD_TMP
ST r5,r0,#FD_PREC
CALL @ncc_putc
LD r4,r0,#FD_TMP
LD r5,r0,#FD_PREC
ADD r4,r4,r13
SUB r5,r5,r13
JMP @nfe_bl
nfe_ed:
LD r15,r0,#FD_RET4
RET

; mpp.nas - C macro preprocessor, raw NaN16.
;
; Runs as a text pass over the source before the lexer.  It handles both
; kinds of #define:
;   - function-like macros: parameters, # stringification, ## pasting,
;     __VA_ARGS__, multi-line bodies (these used to be the only kind);
;   - object-like macros: arbitrary replacement text, including types,
;     storage classes, expressions, declarations, and empty bodies.
;
; Expansion is recursive and applies the C "blue paint" rule: a macro is
; disabled while its own replacement text is rescanned, so self-reference
; and mutual recursion terminate.  Replacement text is never expanded
; inside string literals, character constants, or comments.
;
; #define/#undef lines are consumed by this pass.  #ifdef/#ifndef are
; rewritten to #if 0/#if 1, and defined(NAME) inside #if/#elif is replaced
; with 0/1, so the lexer-side conditional machinery keeps working without
; a duplicate numeric macro table.  A small conditional stack suppresses
; definitions in obvious inactive regions (#if 0 / #ifdef of an undefined
; name); more elaborate #if expressions default to "active" here while the
; lexer still selects the correct branch.
;
; Fast path: if the source has no #define at all, the original word pointer
; is returned unchanged and nothing is copied.
;
; Address note: LA @label is a word address; LA #equ is the numeric (byte)
; address used by LDB/STB.  Source text is byte addressed, so a word pointer
; from the caller is shifted left before scanning and shifted right on return.

.equ MPTAB      1500000      ; 128 entries * 1024 bytes
.equ MPSZ       1024
.equ MPMax      128
.equ MPTMP      1633000      ; scratch identifier
.equ MPARG      1635000      ; 8 arguments * 2048 bytes
.equ MPARGSTEP  2048
.equ MPARGV     1653000      ; 8 * (ptr,len) word pairs
.equ MPSUB      1655000      ; substituted bodies, one 8 KiB slot per depth
.equ MPSUBSZ    8192
.equ MPDEPTHMAX 16
.equ MPDIS      1789000      ; disabled counts, one byte per table entry
.equ MPIFBUF    1789100      ; expanded #if / #elif expression
.equ MPIFBUFSZ  3072
; The preprocessor output lives above the shared shell/ncc image and
; below the ncc IR buffer (byte 4,000,000).
.equ MPOUT1     2400000
.equ MPOUT2     3200000
.equ MPEND      4000000
.equ MPBODY     232          ; function body byte offset
.equ MPBODYMAX  792
.equ MPOBBODY   40           ; object replacement byte offset
.equ MPOBMAX    984
.equ MPPARAMOFF 40
.equ MPPARAMSZ  24
.equ MPPARAMMAX 8
.equ MPIFSTK    980000       ; word-addressed conditional stack, 3 words/level
.equ MPIFMAX    16

.equ W_MPSRC    0xF05DC
.equ W_MPDST    0xF05DD
.equ W_MPBOL    0xF05DE
.equ W_MPENT    0xF05E0
.equ W_MPCUR    0xF05E1
.equ W_MPARGN   0xF05E2
.equ W_MPARGL   0xF05E3
.equ W_MPCHAR   0xF05E4
.equ W_MPN      0xF05E5
.equ W_MPI      0xF05E6
.equ W_MPINW    0xF05E7
.equ W_MPDEPTH  0xF05E8
.equ W_MPQ      0xF05E9
.equ W_MPJ      0xF05EA
.equ W_MPK      0xF05EB
.equ W_MPSTART  0xF05EC
.equ W_MPEND    0xF05ED
.equ W_MPBLEN   0xF05F0
.equ W_MPOUTL   0xF05F1
.equ W_MPENT2   0xF05F2
.equ W_MPVA     0xF05F3
; recursive expansion state
.equ W_MXSRC    0xF060B
.equ W_MXLEN    0xF060C
.equ W_MXDST    0xF060D
.equ W_MXEND    0xF060E
.equ W_MXPOS    0xF060F
.equ W_MPMPSUB  0xF0610
.equ W_MPBODYLEN 0xF0612
.equ W_MPIFMODE 0xF0613
.equ W_MPIFDEP  0xF0614
.equ W_MPIFSKIP 0xF0615
.equ W_MPTMP2   0xF0616
.equ W_MPTMP3   0xF0617
.equ W_MPTMP4   0xF072C
.equ W_MPIFBUFLEN 0xF072D
.equ W_MPIDLEN  0xF072E
.equ W_MPBODYPTR 0xF072F
.equ W_RAWEND   0xF09DC  ; raw string literal end pointer during mpp copy

; ------------------------------------------------------------------ entry
; mp_preprocess: r1=source word ptr -> r1=source word ptr to compile
mp_preprocess:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MPINW
SHL r1,r1,2
ST r1,r0,#W_MPSRC
CALL @mp_has_func
CMP r1,r0
JMP[NE] @mpp_run
LD r1,r0,#W_MPINW
JMP @mpp_retw
mpp_run:
LA r1,#MPOUT1
ST r1,r0,#W_MPDST
CALL @mp_pass
LA r1,#MPOUT1
SHR r1,r1,2
mpp_retw:
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ detection
; mp_has_func: r1=source byte ptr -> 1 if any #define exists.
; The historical name is kept for the small standalone mpp unit tests.
mp_has_func:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MPCUR
MOVI r1,1
ST r1,r0,#W_MPBOL
mhf_l:
LD r1,r0,#W_MPCUR
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @mhf_n
LD r3,r0,#W_MPBOL
CMP r3,r0
JMP[EQ] @mhf_nb
MOVI r3,32
CMP r2,r3
JMP[EQ] @mhf_adv
MOVI r3,9
CMP r2,r3
JMP[EQ] @mhf_adv
MOVI r3,35
CMP r2,r3
JMP[NE] @mhf_nb
; '#' at the beginning of a line
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
CALL @mp_skipsp
LA r2,@mp_s_define
CALL @mp_match_word
CMP r1,r0
JMP[EQ] @mhf_skip_line
JMP @mhf_y
mhf_skip_line:
LD r1,r0,#W_MPCUR
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @mhf_n
MOVI r3,10
CMP r2,r3
JMP[EQ] @mhf_nl2
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
JMP @mhf_skip_line
mhf_nl2:
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
MOVI r2,1
ST r2,r0,#W_MPBOL
JMP @mhf_l
mhf_nb:
ST r0,r0,#W_MPBOL
mhf_adv:
LD r1,r0,#W_MPCUR
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
JMP @mhf_l
mhf_n:
MOVI r1,0
JMP @mhf_d
mhf_y:
MOVI r1,1
mhf_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_skipsp: skip spaces/tabs from W_MPCUR
mp_skipsp:
ST r15,r14,0
ADD r14,r14,r13
mss_l:
LD r1,r0,#W_MPCUR
LDB r2,r1,0
MOVI r3,32
CMP r2,r3
JMP[EQ] @mss_a
MOVI r3,9
CMP r2,r3
JMP[NE] @mss_d
mss_a:
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
JMP @mss_l
mss_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_match_word: r2=packed word-address string -> r1=1, W_MPCUR advanced.
; Rejects a prefix match when the next character is an identifier char.
mp_match_word:
ST r15,r14,0
ADD r14,r14,r13
SHL r2,r2,2
LD r3,r0,#W_MPCUR
mmw_l:
LDB r4,r2,0
CMP r4,r0
JMP[EQ] @mmw_y
LDB r5,r3,0
CMP r4,r5
JMP[NE] @mmw_n
ADD r2,r2,r13
ADD r3,r3,r13
JMP @mmw_l
mmw_y:
LDB r1,r3,0
ST r3,r0,#W_MPCUR
ST r1,r0,#W_MPCHAR
LD r1,r0,#W_MPCHAR
CALL @mp_idc
CMP r1,r0
JMP[NE] @mmw_n
MOVI r1,1
JMP @mmw_d
mmw_n:
MOVI r1,0
mmw_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_id0: r1=char -> r1=1 for identifier start
mp_id0:
ST r1,r0,#W_MPCHAR
LD r2,r0,#W_MPCHAR
MOVI r1,0
MOVI r3,65
CMP r2,r3
JMP[LT] @mid0_low
MOVI r3,90
CMP r2,r3
JMP[LE] @mid0_y
mid0_low:
MOVI r3,97
CMP r2,r3
JMP[LT] @mid0_us
MOVI r3,122
CMP r2,r3
JMP[LE] @mid0_y
mid0_us:
MOVI r3,95
CMP r2,r3
JMP[EQ] @mid0_y
MOVI r3,128
CMPS r2,r3
JMP[GE] @mid0_y
JMP @mid0_d
mid0_y:
MOVI r1,1
mid0_d:
RET

; mp_idc: r1=char -> r1=1 for identifier continuation
mp_idc:
ST r15,r14,0
ADD r14,r14,r13
CALL @mp_id0
CMP r1,r0
JMP[NE] @midc_y
LD r2,r0,#W_MPCHAR
MOVI r3,48
CMP r2,r3
JMP[LT] @midc_n
MOVI r3,57
CMP r2,r3
JMP[GT] @midc_n
midc_y:
MOVI r1,1
JMP @midc_d
midc_n:
MOVI r1,0
midc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_try_ucn: r1=src r2=end (0 = NUL-terminated) r3=dst
; Valid identifier UCN (\uXXXX / \UXXXXXXXX, codepoint >=0xA0, not a
; surrogate, <=0x10FFFF) at src is encoded as UTF-8 into dst, returning
; r1=new src and r2=encoded length.  Otherwise returns r1=src, r2=0.
; Preserves r4/r5 so token scanners can keep dst/length there.
mp_try_ucn:
ADD r8,r1,r0
LDB r6,r1,0
MOVI r9,92
CMP r6,r9
JMP[NE] @mtu_no
ADD r7,r1,r13
CMP r2,r0
JMP[EQ] @mtu_b1
CMPS r7,r2
JMP[GE] @mtu_no
mtu_b1:
LDB r6,r7,0
MOVI r9,117
CMP r6,r9
JMP[EQ] @mtu_u
MOVI r9,85
CMP r6,r9
JMP[NE] @mtu_no
MOVI r11,8
MOVI r10,10
JMP @mtu_bound
mtu_u:
MOVI r11,4
MOVI r10,6
mtu_bound:
CMP r2,r0
JMP[EQ] @mtu_parse
ADD r7,r1,r10
CMPS r7,r2
JMP[GT] @mtu_no
mtu_parse:
ADD r7,r1,r13
ADD r7,r7,r13
MOVI r12,0
mtu_hex_l:
CMP r11,r0
JMP[EQ] @mtu_validate
LDB r6,r7,0
MOVI r9,48
CMPS r6,r9
JMP[LT] @mtu_no
MOVI r9,58
CMPS r6,r9
JMP[GE] @mtu_hex_alpha
ADDI r6,r6,-48
JMP @mtu_hex_got
mtu_hex_alpha:
MOVI r9,65
CMPS r6,r9
JMP[LT] @mtu_no
MOVI r9,71
CMPS r6,r9
JMP[GE] @mtu_hex_lc
ADDI r6,r6,-55
JMP @mtu_hex_got
mtu_hex_lc:
MOVI r9,97
CMPS r6,r9
JMP[LT] @mtu_no
MOVI r9,103
CMPS r6,r9
JMP[GE] @mtu_no
ADDI r6,r6,-87
mtu_hex_got:
SHL r12,r12,4
ADD r12,r12,r6
LA r9,0x10FFFF
CMPS r12,r9
JMP[GT] @mtu_no
ADD r7,r7,r13
SUB r11,r11,r13
JMP @mtu_hex_l
mtu_validate:
MOVI r9,0xA0
CMPS r12,r9
JMP[LT] @mtu_no
LA r9,0xD800
CMPS r12,r9
JMP[LT] @mtu_enc
LA r9,0xDFFF
CMPS r12,r9
JMP[LE] @mtu_no
mtu_enc:
MOVI r9,0x7FF
CMPS r12,r9
JMP[LE] @mtu_enc2
MOVI r9,0xFFFF
CMPS r12,r9
JMP[LE] @mtu_enc3
SHR r6,r12,18
MOVI r9,0xF0
ADD r6,r6,r9
STB r6,r3,0
SHR r6,r12,12
MOVI r9,0x3F
BOOL.8 r6,r6,r9
MOVI r9,0x80
ADD r6,r6,r9
STB r6,r3,1
SHR r6,r12,6
MOVI r9,0x3F
BOOL.8 r6,r6,r9
MOVI r9,0x80
ADD r6,r6,r9
STB r6,r3,2
MOVI r9,0x3F
BOOL.8 r6,r12,r9
MOVI r9,0x80
ADD r6,r6,r9
STB r6,r3,3
MOVI r2,4
JMP @mtu_fin
mtu_enc3:
SHR r6,r12,12
MOVI r9,0xE0
ADD r6,r6,r9
STB r6,r3,0
SHR r6,r12,6
MOVI r9,0x3F
BOOL.8 r6,r6,r9
MOVI r9,0x80
ADD r6,r6,r9
STB r6,r3,1
MOVI r9,0x3F
BOOL.8 r6,r12,r9
MOVI r9,0x80
ADD r6,r6,r9
STB r6,r3,2
MOVI r2,3
JMP @mtu_fin
mtu_enc2:
SHR r6,r12,6
MOVI r9,0xC0
ADD r6,r6,r9
STB r6,r3,0
MOVI r9,0x3F
BOOL.8 r6,r12,r9
MOVI r9,0x80
ADD r6,r6,r9
STB r6,r3,1
MOVI r2,2
mtu_fin:
ADD r1,r8,r10
RET
mtu_no:
ADD r1,r8,r0
MOVI r2,0
RET

; mp_take_ident: r1=src r2=end (0 = NUL-terminated) r3=dst
; Scan an identifier (raw UTF-8 bytes and/or valid UCN escapes) into dst
; as canonical UTF-8.  Returns r1=new src, r2=canonical byte length (0 when
; no identifier starts at src).
mp_take_ident:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
mti_l:
ADDI r3,r14,-4
LD r1,r3,0
ADDI r3,r14,-3
LD r2,r3,0
CMP r2,r0
JMP[EQ] @mti_inbounds
CMPS r1,r2
JMP[GE] @mti_fin
mti_inbounds:
LDB r6,r1,0
MOVI r7,92
CMP r6,r7
JMP[NE] @mti_raw
; valid UCN escape?
ADDI r3,r14,-1
LD r7,r3,0
ADDI r3,r14,-2
LD r3,r3,0
ADD r3,r3,r7
CALL @mp_try_ucn
CMP r2,r0
JMP[EQ] @mti_fin
ADDI r3,r14,-4
ST r1,r3,0
ADDI r3,r14,-1
LD r4,r3,0
ADD r4,r4,r2
ST r4,r3,0
JMP @mti_l
mti_raw:
ADD r1,r6,r0
ADDI r3,r14,-1
LD r7,r3,0
CMP r7,r0
JMP[NE] @mti_idc
CALL @mp_id0
JMP @mti_idcheck
mti_idc:
CALL @mp_idc
mti_idcheck:
CMP r1,r0
JMP[EQ] @mti_fin
LD r6,r0,#W_MPCHAR
ADDI r3,r14,-1
LD r7,r3,0
ADDI r4,r14,-2
LD r4,r4,0
ADD r4,r4,r7
STB r6,r4,0
ADD r7,r7,r13
ST r7,r3,0
ADDI r4,r14,-4
LD r1,r4,0
ADD r1,r1,r13
ST r1,r4,0
JMP @mti_l
mti_fin:
ADDI r3,r14,-4
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
ADDI r14,r14,-5
LD r15,r14,0
RET

; ------------------------------------------------------------------ output
; mp_putc: r1=char -> append to W_MPDST
mp_putc:
LD r2,r0,#W_MPDST
LA r3,#MPEND
CMP r2,r3
JMP[GE] @mpc_d
STB r1,r2,0
ADD r2,r2,r13
ST r2,r0,#W_MPDST
mpc_d:
RET

; mp_copy1: copy the byte at W_MPSRC, advance, track beginning-of-line
mp_copy1:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_MPSRC
LDB r1,r2,0
ST r1,r0,#W_MPCHAR
CALL @mp_putc
LD r1,r0,#W_MPCHAR
MOVI r2,10
CMP r1,r2
JMP[EQ] @mpc1_nl
ST r0,r0,#W_MPBOL
JMP @mpc1_d
mpc1_nl:
MOVI r1,1
ST r1,r0,#W_MPBOL
mpc1_d:
LD r2,r0,#W_MPSRC
ADD r2,r2,r13
ST r2,r0,#W_MPSRC
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_copy_line: copy from W_MPSRC through newline; sets W_MPBOL
mp_copy_line:
ST r15,r14,0
ADD r14,r14,r13
mcl_l:
LD r1,r0,#W_MPSRC
LDB r1,r1,0
CMP r1,r0
JMP[EQ] @mcl_d
ST r1,r0,#W_MPCHAR
CALL @mp_putc
LD r1,r0,#W_MPCHAR
LD r2,r0,#W_MPSRC
ADD r2,r2,r13
ST r2,r0,#W_MPSRC
MOVI r2,10
CMP r1,r2
JMP[NE] @mcl_l
MOVI r1,1
ST r1,r0,#W_MPBOL
JMP @mcl_d2
mcl_d:
ST r0,r0,#W_MPBOL
mcl_d2:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_copy_lit: W_MPSRC at opening quote, W_MPQ holds it; copies through
; the closing quote, honouring backslash escapes.
mp_copy_lit:
ST r15,r14,0
ADD r14,r14,r13
CALL @mp_copy1
mclt_l:
LD r1,r0,#W_MPSRC
LDB r1,r1,0
CMP r1,r0
JMP[EQ] @mclt_d
ST r1,r0,#W_MPCHAR
CALL @mp_copy1
LD r1,r0,#W_MPCHAR
MOVI r2,92
CMP r1,r2
JMP[EQ] @mclt_esc
LD r2,r0,#W_MPQ
CMP r1,r2
JMP[NE] @mclt_l
JMP @mclt_d
mclt_esc:
CALL @mp_copy1
JMP @mclt_l
mclt_d:
ST r0,r0,#W_MPBOL
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ table
; Entry: 0 used, 1 nparams, 2 namelen, 3/4 bodylen (16-bit),
;        8.. name, 40.. params (24 bytes each), 232.. function body.
; Object-like entries (nparams=0) store their replacement at 40.
; mp_find_name: r1=name ptr r2=len -> r1=entry or 0
mp_find_name:
ST r1,r0,#W_MPK
ST r2,r0,#W_MPN
MOVI r3,0
mfn_l:
MOVI r4,#MPMax
CMP r3,r4
JMP[GE] @mfn_n
MOVI r4,#MPSZ
MUL r4,r3,r4
LA r5,#MPTAB
ADD r4,r4,r5
LDB r5,r4,0
CMP r5,r0
JMP[EQ] @mfn_nx
LDB r5,r4,2
LD r6,r0,#W_MPN
CMP r5,r6
JMP[NE] @mfn_nx
LD r5,r0,#W_MPK
MOVI r6,0
mfn_c:
LD r7,r0,#W_MPN
CMP r6,r7
JMP[GE] @mfn_y
ADD r7,r4,r6
ADDI r7,r7,8
LDB r7,r7,0
ADD r8,r5,r6
LDB r8,r8,0
CMP r7,r8
JMP[NE] @mfn_nx
ADD r6,r6,r13
JMP @mfn_c
mfn_y:
ADD r1,r4,r0
RET
mfn_nx:
ADD r3,r3,r13
JMP @mfn_l
mfn_n:
MOVI r1,0
RET

; mp_ent_index: r1=entry -> r1=entry index (entry size is 1024)
mp_ent_index:
LA r2,#MPTAB
SUB r1,r1,r2
SHR r1,r1,10
RET

; mp_ent_disabled: r1=index -> r1=1 if currently being expanded
mp_ent_disabled:
LA r2,#MPDIS
ADD r2,r2,r1
LDB r2,r2,0
CMP r2,r0
MOVI r1,0
MOVI[NE] r1,1
RET

; mp_get_bodylen: r1=entry -> r1=16-bit body length
mp_get_bodylen:
LDB r2,r1,3
LDB r3,r1,4
SHL r3,r3,8
BOOL.14 r1,r2,r3
RET

; mp_define_func: name in MPTMP/W_MPN, W_MPCUR at '('.
; Stores params and body; leaves W_MPCUR at newline (or NUL).
mp_define_func:
ST r15,r14,0
ADD r14,r14,r13
LA r1,#MPTMP
LD r2,r0,#W_MPN
CALL @mp_find_name
CMP r1,r0
JMP[NE] @mdf_have
MOVI r3,0
mdf_alloc:
MOVI r4,#MPMax
CMP r3,r4
JMP[GE] @mdf_full
MOVI r4,#MPSZ
MUL r4,r3,r4
LA r5,#MPTAB
ADD r4,r4,r5
LDB r5,r4,0
CMP r5,r0
JMP[EQ] @mdf_use
ADD r3,r3,r13
JMP @mdf_alloc
mdf_full:
MOVI r1,0
JMP @mdf_d
mdf_use:
ADD r1,r4,r0
mdf_have:
ST r1,r0,#W_MPENT
ST r0,r0,#W_MPENT2
MOVI r4,1
STB r4,r1,0
MOVI r4,1
STB r4,r1,1
LD r4,r0,#W_MPN
STB r4,r1,2
STB r0,r1,3
STB r0,r1,4
MOVI r4,1
STB r4,r1,5
; copy the name
MOVI r4,0
mdf_name:
LD r5,r0,#W_MPN
CMP r4,r5
JMP[GE] @mdf_params
LA r6,#MPTMP
ADD r6,r6,r4
LDB r6,r6,0
LD r7,r0,#W_MPENT
ADD r7,r7,r4
ADDI r7,r7,8
STB r6,r7,0
ADD r4,r4,r13
JMP @mdf_name
mdf_params:
; consume '('
LD r1,r0,#W_MPCUR
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
CALL @mp_skipsp
ST r0,r0,#W_MPARGN
mdf_pl:
LD r1,r0,#W_MPCUR
LDB r2,r1,0
MOVI r3,41
CMP r2,r3
JMP[EQ] @mdf_pdone
MOVI r3,46
CMP r2,r3
JMP[EQ] @mdf_variadic
; read one canonical parameter name into slot W_MPARGN
LD r2,r0,#W_MPARGN
MOVI r3,#MPPARAMMAX
CMP r2,r3
JMP[GE] @mdf_pskip
LD r1,r0,#W_MPCUR
MOVI r2,0
LA r3,#MPTMP
CALL @mp_take_ident
CMP r2,r0
JMP[EQ] @mdf_badparam
ST r1,r0,#W_MPCUR
; canonical duplicate parameter name check via the shared parameter table:
; temporarily expose the current count and look up the newly canonicalized
; identifier (MPTMP/r2).  On match emit an invalid '@' into the preprocessed
; output so the lexer reports a deterministic !C001E instead of silently
; accepting the redefinition; restore r2 from mp_param_find's W_MPN.
LD r3,r0,#W_MPENT
LD r4,r0,#W_MPARGN
STB r4,r3,1
LA r1,#MPTMP
CALL @mp_param_find
LA r3,0xFFFFFFFF
CMP r1,r3
JMP[EQ] @mdf_dup_ok
LD r10,r0,#W_MPDST
LA r11,#MPEND
CMP r10,r11
JMP[GE] @mdf_dup_ok
MOVI r11,64
STB r11,r10,0
ADD r10,r10,r13
ST r10,r0,#W_MPDST
mdf_dup_ok:
LD r2,r0,#W_MPN
LD r4,r0,#W_MPARGN
MOVI r5,#MPPARAMSZ
MUL r4,r4,r5
LD r5,r0,#W_MPENT
ADD r4,r5,r4
ADDI r4,r4,#MPPARAMOFF
MOVI r5,0
LA r6,#MPTMP
mdf_pc:
CMP r5,r2
JMP[GE] @mdf_pc_end
MOVI r7,22
CMP r5,r7
JMP[GE] @mdf_pc_end
LDB r7,r6,0
ADDI r3,r4,1
ADD r3,r3,r5
STB r7,r3,0
ADD r5,r5,r13
ADD r6,r6,r13
JMP @mdf_pc
mdf_pc_end:
STB r5,r4,0
JMP @mdf_pend
mdf_badparam:
; leave an invalid parameter character in the output for the lexer
LD r2,r0,#W_MPCUR
LDB r1,r2,0
CALL @mp_putc
LD r1,r0,#W_MPCUR
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
JMP @mdf_pskip
mdf_variadic:
LD r1,r0,#W_MPCUR
ADDI r1,r1,3
ST r1,r0,#W_MPCUR
MOVI r1,1
ST r1,r0,#W_MPENT2
CALL @mp_skipsp
JMP @mdf_pl
mdf_pend:
LD r1,r0,#W_MPARGN
ADD r1,r1,r13
ST r1,r0,#W_MPARGN
mdf_pskip:
CALL @mp_skipsp
LD r1,r0,#W_MPCUR
LDB r2,r1,0
MOVI r3,44
CMP r2,r3
JMP[NE] @mdf_pl
LD r1,r0,#W_MPCUR
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
CALL @mp_skipsp
JMP @mdf_pl
mdf_pdone:
LD r1,r0,#W_MPCUR
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
LD r2,r0,#W_MPENT
LD r1,r0,#W_MPARGN
LD r3,r0,#W_MPENT2
CMP r3,r0
JMP[EQ] @mdf_pd_st
SHL r3,r3,7
ADD r1,r1,r3
mdf_pd_st:
STB r1,r2,1
; body starts after spaces (newlines are not part of the body)
CALL @mp_skipsp
MOVI r4,0
mdf_body:
LD r1,r0,#W_MPCUR
LDB r1,r1,0
CMP r1,r0
JMP[EQ] @mdf_bdone
MOVI r2,10
CMP r1,r2
JMP[EQ] @mdf_bdone
MOVI r2,13
CMP r1,r2
JMP[EQ] @mdf_bdone
; backslash-newline continuation
MOVI r2,92
CMP r1,r2
JMP[NE] @mdf_bstore
LD r2,r0,#W_MPCUR
LDB r2,r2,1
MOVI r3,10
CMP r2,r3
JMP[EQ] @mdf_bcont
MOVI r3,13
CMP r2,r3
JMP[NE] @mdf_bstore
LD r2,r0,#W_MPCUR
LDB r2,r2,2
MOVI r3,10
CMP r2,r3
JMP[EQ] @mdf_bcont3
mdf_bcont:
LD r1,r0,#W_MPCUR
ADDI r1,r1,2
ST r1,r0,#W_MPCUR
JMP @mdf_body
mdf_bcont3:
LD r1,r0,#W_MPCUR
ADDI r1,r1,3
ST r1,r0,#W_MPCUR
JMP @mdf_body
mdf_bstore:
MOVI r2,#MPBODYMAX
CMP r4,r2
JMP[GE] @mdf_badv
LD r2,r0,#W_MPENT
ADD r2,r2,r4
ADDI r2,r2,#MPBODY
STB r1,r2,0
ADD r4,r4,r13
mdf_badv:
LD r1,r0,#W_MPCUR
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
JMP @mdf_body
mdf_bdone:
LD r2,r0,#W_MPENT
STB r4,r2,3
SHR r4,r4,8
STB r4,r2,4
MOVI r1,1
JMP @mdf_d
mdf_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_define_obj: name in MPTMP/W_MPN, W_MPCUR after the name.
; Stores arbitrary replacement text at offset 40; leaves W_MPCUR at newline.
mp_define_obj:
ST r15,r14,0
ADD r14,r14,r13
LA r1,#MPTMP
LD r2,r0,#W_MPN
CALL @mp_find_name
CMP r1,r0
JMP[NE] @mdo_have
MOVI r3,0
mdo_alloc:
MOVI r4,#MPMax
CMP r3,r4
JMP[GE] @mdo_full
MOVI r4,#MPSZ
MUL r4,r3,r4
LA r5,#MPTAB
ADD r4,r4,r5
LDB r5,r4,0
CMP r5,r0
JMP[EQ] @mdo_use
ADD r3,r3,r13
JMP @mdo_alloc
mdo_full:
MOVI r1,0
JMP @mdo_d
mdo_use:
ADD r1,r4,r0
mdo_have:
ST r1,r0,#W_MPENT
MOVI r4,1
STB r4,r1,0
STB r0,r1,1
LD r4,r0,#W_MPN
STB r4,r1,2
STB r0,r1,3
STB r0,r1,4
STB r0,r1,5
; copy the name
MOVI r4,0
mdo_name:
LD r5,r0,#W_MPN
CMP r4,r5
JMP[GE] @mdo_body
LA r6,#MPTMP
ADD r6,r6,r4
LDB r6,r6,0
LD r7,r0,#W_MPENT
ADD r7,r7,r4
ADDI r7,r7,8
STB r6,r7,0
ADD r4,r4,r13
JMP @mdo_name
mdo_body:
CALL @mp_skipsp
MOVI r4,0
mdo_bl:
LD r1,r0,#W_MPCUR
LDB r1,r1,0
CMP r1,r0
JMP[EQ] @mdo_done
MOVI r2,10
CMP r1,r2
JMP[EQ] @mdo_done
MOVI r2,13
CMP r1,r2
JMP[EQ] @mdo_done
; backslash-newline continuation (also \r\n)
MOVI r2,92
CMP r1,r2
JMP[NE] @mdo_store
LD r2,r0,#W_MPCUR
LDB r2,r2,1
MOVI r3,10
CMP r2,r3
JMP[EQ] @mdo_cont
MOVI r3,13
CMP r2,r3
JMP[NE] @mdo_store
LD r2,r0,#W_MPCUR
LDB r2,r2,2
MOVI r3,10
CMP r2,r3
JMP[EQ] @mdo_cont3
LD r1,r0,#W_MPCUR
ADDI r1,r1,2
ST r1,r0,#W_MPCUR
JMP @mdo_bl
mdo_cont3:
LD r1,r0,#W_MPCUR
ADDI r1,r1,3
ST r1,r0,#W_MPCUR
JMP @mdo_bl
mdo_cont:
LD r1,r0,#W_MPCUR
ADDI r1,r1,2
ST r1,r0,#W_MPCUR
JMP @mdo_bl
mdo_store:
MOVI r2,#MPOBMAX
CMP r4,r2
JMP[GE] @mdo_adv
LD r2,r0,#W_MPENT
ADD r2,r2,r4
ADDI r2,r2,#MPOBBODY
STB r1,r2,0
ADD r4,r4,r13
mdo_adv:
LD r1,r0,#W_MPCUR
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
JMP @mdo_bl
mdo_done:
LD r2,r0,#W_MPENT
STB r4,r2,3
SHR r4,r4,8
STB r4,r2,4
MOVI r1,1
JMP @mdo_d
mdo_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ pass
; mp_pass: copy/expand W_MPSRC into W_MPDST, one recursive pass.
mp_pass:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,1
ST r1,r0,#W_MPBOL
ST r0,r0,#W_MPDEPTH
ST r0,r0,#W_MPIFSKIP
ST r0,r0,#W_MPIFDEP
mp_l:
LD r1,r0,#W_MPSRC
LDB r1,r1,0
CMP r1,r0
JMP[EQ] @mp_fin
LD r2,r0,#W_MPBOL
CMP r2,r0
JMP[EQ] @mp_nb
MOVI r2,32
CMP r1,r2
JMP[EQ] @mp_bolws
MOVI r2,9
CMP r1,r2
JMP[EQ] @mp_bolws
MOVI r2,35
CMP r1,r2
JMP[EQ] @mp_bolhash
JMP @mp_nb
mp_bolws:
CALL @mp_putc
LD r1,r0,#W_MPSRC
ADD r1,r1,r13
ST r1,r0,#W_MPSRC
JMP @mp_l
mp_bolhash:
CALL @mp_directive
JMP @mp_l
mp_nb:
ST r0,r0,#W_MPBOL
LD r1,r0,#W_MPIFSKIP
CMP r1,r0
JMP[NE] @mp_skip_line
CALL @mp_scan
JMP @mp_l
mp_skip_line:
CALL @mp_copy_line
JMP @mp_l
mp_fin:
MOVI r1,0
CALL @mp_putc
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_encprefix: r1=ptr, r2=end ptr (0 = NUL-terminated source)
; -> r1=1 for L/U/u prefix before a quote, 2 for u8 before a quote, else 0.
mp_encprefix:
LDB r3,r1,0
CMP r3,r0
JMP[EQ] @mpep_no
MOVI r4,76
CMP r3,r4
JMP[EQ] @mpep_one
MOVI r4,85
CMP r3,r4
JMP[EQ] @mpep_one
MOVI r4,117
CMP r3,r4
JMP[NE] @mpep_no
ADD r5,r1,r13
CMP r2,r0
JMP[EQ] @mpep_u_unb
CMPS r5,r2
JMP[GE] @mpep_no
mpep_u_unb:
LDB r3,r5,0
CMP r3,r0
JMP[EQ] @mpep_no
MOVI r4,34
CMP r3,r4
JMP[EQ] @mpep_ret1
MOVI r4,39
CMP r3,r4
JMP[EQ] @mpep_ret1
MOVI r4,56
CMP r3,r4
JMP[NE] @mpep_no
ADD r5,r5,r13
CMP r2,r0
JMP[EQ] @mpep_u8_unb
CMPS r5,r2
JMP[GE] @mpep_no
mpep_u8_unb:
LDB r3,r5,0
CMP r3,r0
JMP[EQ] @mpep_no
MOVI r4,34
CMP r3,r4
JMP[EQ] @mpep_ret2
MOVI r4,39
CMP r3,r4
JMP[EQ] @mpep_ret2
JMP @mpep_no
mpep_one:
ADD r5,r1,r13
CMP r2,r0
JMP[EQ] @mpep_one_unb
CMPS r5,r2
JMP[GE] @mpep_no
mpep_one_unb:
LDB r3,r5,0
CMP r3,r0
JMP[EQ] @mpep_no
MOVI r4,34
CMP r3,r4
JMP[EQ] @mpep_ret1
MOVI r4,39
CMP r3,r4
JMP[EQ] @mpep_ret1
JMP @mpep_no
mpep_ret1:
MOVI r1,1
RET
mpep_ret2:
MOVI r1,2
RET
mpep_no:
MOVI r1,0
RET

; mp_raw_end: r1=ptr r2=end (0 = NUL-terminated source)
; If a C++ raw string literal starts at ptr, return r1=pointer just past the
; closing quote; otherwise return 0.  Delimiter is 0..16 chars, excluding
; space/tab/VT/FF/CR/LF, '(' ')' and backslash; content is scanned for
; )delim" with CR/CRLF normalization irrelevant to locating the end.
mp_raw_end:
LDB r7,r1,0
MOVI r8,82
CMP r7,r8
JMP[EQ] @mre_one
MOVI r8,76
CMP r7,r8
JMP[EQ] @mre_try2
MOVI r8,85
CMP r7,r8
JMP[EQ] @mre_try2
MOVI r8,117
CMP r7,r8
JMP[EQ] @mre_try_u
JMP @mre_invalid
mre_one:
ADD r3,r1,r13
CMP r2,r0
JMP[EQ] @mre_one_b
CMPS r3,r2
JMP[GE] @mre_invalid
mre_one_b:
LDB r7,r3,0
MOVI r8,34
CMP r7,r8
JMP[NE] @mre_invalid
MOVI r3,1
JMP @mre_have_prefix
mre_try_u:
ADD r3,r1,r13
CMP r2,r0
JMP[EQ] @mre_u_b1
CMPS r3,r2
JMP[GE] @mre_invalid
mre_u_b1:
LDB r7,r3,0
MOVI r8,56
CMP r7,r8
JMP[NE] @mre_try2
ADD r3,r1,r13
ADD r3,r3,r13
CMP r2,r0
JMP[EQ] @mre_u8_b2
CMPS r3,r2
JMP[GE] @mre_invalid
mre_u8_b2:
LDB r7,r3,0
MOVI r8,82
CMP r7,r8
JMP[NE] @mre_invalid
ADD r3,r1,r13
ADD r3,r3,r13
ADD r3,r3,r13
CMP r2,r0
JMP[EQ] @mre_u8_b3
CMPS r3,r2
JMP[GE] @mre_invalid
mre_u8_b3:
LDB r7,r3,0
MOVI r8,34
CMP r7,r8
JMP[NE] @mre_invalid
MOVI r3,3
JMP @mre_have_prefix
mre_try2:
ADD r3,r1,r13
CMP r2,r0
JMP[EQ] @mre_p2_b1
CMPS r3,r2
JMP[GE] @mre_invalid
mre_p2_b1:
LDB r7,r3,0
MOVI r8,82
CMP r7,r8
JMP[NE] @mre_invalid
ADD r3,r1,r13
ADD r3,r3,r13
CMP r2,r0
JMP[EQ] @mre_p2_b2
CMPS r3,r2
JMP[GE] @mre_invalid
mre_p2_b2:
LDB r7,r3,0
MOVI r8,34
CMP r7,r8
JMP[NE] @mre_invalid
MOVI r3,2
mre_have_prefix:
ADD r4,r1,r3
ADD r4,r4,r13
ADD r3,r4,r0
MOVI r5,0
mre_del_l:
CMP r2,r0
JMP[EQ] @mre_del_nb
CMPS r3,r2
JMP[GE] @mre_invalid
mre_del_nb:
LDB r7,r3,0
CMP r7,r0
JMP[EQ] @mre_invalid
MOVI r8,40
CMP r7,r8
JMP[EQ] @mre_del_done
MOVI r8,32
CMP r7,r8
JMP[EQ] @mre_invalid
MOVI r8,9
CMP r7,r8
JMP[EQ] @mre_invalid
MOVI r8,10
CMP r7,r8
JMP[EQ] @mre_invalid
MOVI r8,11
CMP r7,r8
JMP[EQ] @mre_invalid
MOVI r8,12
CMP r7,r8
JMP[EQ] @mre_invalid
MOVI r8,13
CMP r7,r8
JMP[EQ] @mre_invalid
MOVI r8,41
CMP r7,r8
JMP[EQ] @mre_invalid
MOVI r8,92
CMP r7,r8
JMP[EQ] @mre_invalid
MOVI r8,16
CMPS r5,r8
JMP[GE] @mre_invalid
ADD r3,r3,r13
ADD r5,r5,r13
JMP @mre_del_l
mre_del_done:
ADD r6,r3,r13
mre_body_l:
CMP r2,r0
JMP[EQ] @mre_body_nb
CMPS r6,r2
JMP[GE] @mre_invalid
mre_body_nb:
LDB r7,r6,0
CMP r7,r0
JMP[EQ] @mre_invalid
MOVI r8,41
CMP r7,r8
JMP[NE] @mre_next
MOVI r9,0
mre_cmp_l:
CMPS r9,r5
JMP[GE] @mre_cmp_q
ADD r10,r6,r13
ADD r10,r10,r9
CMP r2,r0
JMP[EQ] @mre_cmp_nb1
CMPS r10,r2
JMP[GE] @mre_invalid
mre_cmp_nb1:
LDB r7,r10,0
ADD r11,r4,r9
LDB r8,r11,0
CMP r7,r8
JMP[NE] @mre_next
ADD r9,r9,r13
JMP @mre_cmp_l
mre_cmp_q:
ADD r10,r6,r13
ADD r10,r10,r5
CMP r2,r0
JMP[EQ] @mre_cmp_nb2
CMPS r10,r2
JMP[GE] @mre_invalid
mre_cmp_nb2:
LDB r7,r10,0
MOVI r8,34
CMP r7,r8
JMP[NE] @mre_next
ADD r1,r10,r13
RET
mre_next:
ADD r6,r6,r13
JMP @mre_body_l
mre_invalid:
MOVI r1,0
RET

; mp_scan: one normal-text token/character at W_MPSRC
mp_scan:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MPSRC
LDB r1,r1,0
ST r1,r0,#W_MPCHAR
MOVI r2,34
CMP r1,r2
JMP[EQ] @mp_str
MOVI r2,39
CMP r1,r2
JMP[EQ] @mp_chr
MOVI r2,47
CMP r1,r2
JMP[EQ] @mp_slash
; raw string literals are copied atomically without macro expansion
LD r1,r0,#W_MPSRC
MOVI r2,0
CALL @mp_raw_end
CMP r1,r0
JMP[EQ] @mp_not_raw
ST r1,r0,#W_RAWEND
mp_raw_cp:
LD r1,r0,#W_MPSRC
LD r2,r0,#W_RAWEND
CMP r1,r2
JMP[GE] @mp_s_d
CALL @mp_copy1
JMP @mp_raw_cp
mp_not_raw:
; encoding prefix followed immediately by a quote is part of the literal
; token and must not be macro-expanded
LD r1,r0,#W_MPSRC
MOVI r2,0
CALL @mp_encprefix
CMP r1,r0
JMP[EQ] @mp_not_pref
MOVI r2,2
CMP r1,r2
JMP[NE] @mp_pref_copy
CALL @mp_copy1
mp_pref_copy:
CALL @mp_copy1
JMP @mp_s_d
mp_not_pref:
LD r1,r0,#W_MPCHAR
MOVI r2,92
CMP r1,r2
JMP[NE] @mp_scan_idchk
LD r1,r0,#W_MPSRC
MOVI r2,0
LA r3,#MPTMP
CALL @mp_try_ucn
CMP r2,r0
JMP[NE] @mp_ident
mp_scan_idchk:
LD r1,r0,#W_MPCHAR
CALL @mp_id0
CMP r1,r0
JMP[NE] @mp_ident
CALL @mp_copy1
JMP @mp_s_d
mp_str:
MOVI r1,34
ST r1,r0,#W_MPQ
CALL @mp_copy_lit
JMP @mp_s_d
mp_chr:
MOVI r1,39
ST r1,r0,#W_MPQ
CALL @mp_copy_lit
JMP @mp_s_d
mp_slash:
LD r1,r0,#W_MPSRC
LDB r2,r1,1
MOVI r3,47
CMP r2,r3
JMP[EQ] @mp_lcom
MOVI r3,42
CMP r2,r3
JMP[EQ] @mp_bcom
CALL @mp_copy1
JMP @mp_s_d
mp_lcom:
CALL @mp_copy1
CALL @mp_copy1
mp_lcom_l:
LD r1,r0,#W_MPSRC
LDB r1,r1,0
CMP r1,r0
JMP[EQ] @mp_s_d
CALL @mp_copy1
LD r1,r0,#W_MPCHAR
MOVI r2,10
CMP r1,r2
JMP[NE] @mp_lcom_l
JMP @mp_s_d
mp_bcom:
CALL @mp_copy1
CALL @mp_copy1
mp_bcom_l:
LD r1,r0,#W_MPSRC
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @mp_s_d
MOVI r3,42
CMP r2,r3
JMP[NE] @mp_bcom_a
LDB r3,r1,1
MOVI r4,47
CMP r3,r4
JMP[NE] @mp_bcom_a
CALL @mp_copy1
CALL @mp_copy1
JMP @mp_s_d
mp_bcom_a:
CALL @mp_copy1
JMP @mp_bcom_l
mp_s_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_ident: identifier at W_MPSRC, expand or copy
mp_ident:
ST r15,r14,0
ADD r14,r14,r13
LA r4,#MPTMP
MOVI r5,0
mp_id_l:
LD r1,r0,#W_MPSRC
LDB r6,r1,0
MOVI r2,92
CMP r6,r2
JMP[NE] @mp_id_raw
MOVI r2,0
ADD r3,r4,r0
CALL @mp_try_ucn
CMP r2,r0
JMP[EQ] @mp_id_end
ADD r4,r4,r2
ADD r5,r5,r2
ST r1,r0,#W_MPSRC
JMP @mp_id_l
mp_id_raw:
LD r1,r0,#W_MPSRC
LDB r1,r1,0
CALL @mp_idc
CMP r1,r0
JMP[EQ] @mp_id_end
LD r1,r0,#W_MPSRC
LDB r1,r1,0
STB r1,r4,0
ADD r4,r4,r13
ADD r5,r5,r13
LD r1,r0,#W_MPSRC
ADD r1,r1,r13
ST r1,r0,#W_MPSRC
JMP @mp_id_l
mp_id_end:
ST r5,r0,#W_MPN
ST r5,r0,#W_MPIDLEN
LA r1,#MPTMP
LD r2,r0,#W_MPN
CALL @mp_find_name
CMP r1,r0
JMP[EQ] @mp_copy_id
ST r1,r0,#W_MPENT
CALL @mp_ent_index
ST r1,r0,#W_MPTMP2
CALL @mp_ent_disabled
CMP r1,r0
JMP[NE] @mp_copy_id
LD r1,r0,#W_MPENT
LDB r2,r1,5
CMP r2,r0
JMP[EQ] @mp_obj
; function-like: only expand when '(' follows (after whitespace)
LD r1,r0,#W_MPSRC
ST r1,r0,#W_MPSTART
ST r1,r0,#W_MPCUR
mp_call_sp:
LD r1,r0,#W_MPCUR
LDB r2,r1,0
MOVI r3,32
CMP r2,r3
JMP[EQ] @mp_call_sp_a
MOVI r3,9
CMP r2,r3
JMP[EQ] @mp_call_sp_a
MOVI r3,10
CMP r2,r3
JMP[EQ] @mp_call_sp_a
MOVI r3,13
CMP r2,r3
JMP[NE] @mp_call_chk
mp_call_sp_a:
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
JMP @mp_call_sp
mp_call_chk:
MOVI r3,40
CMP r2,r3
JMP[NE] @mp_copy_id
LD r1,r0,#W_MPCUR
ST r1,r0,#W_MPSRC
CALL @mp_expand_call
CMP r1,r0
JMP[EQ] @mp_call_fail
ST r1,r0,#W_MPBODYLEN
ST r2,r0,#W_MPBODYPTR
LD r1,r0,#W_MPSRC
ST r1,r0,#W_MPTMP4
LD r1,r0,#W_MPBODYPTR
LD r2,r0,#W_MPBODYLEN
LD r3,r0,#W_MPTMP2
LD r4,r0,#W_MPDST
LA r5,#MPEND
CALL @mp_expand_macro
ST r1,r0,#W_MPDST
LD r1,r0,#W_MPTMP4
ST r1,r0,#W_MPSRC
CALL @mp_leave_call
ST r0,r0,#W_MPBOL
JMP @mp_i_d
mp_call_fail:
LD r1,r0,#W_MPSTART
ST r1,r0,#W_MPSRC
JMP @mp_copy_id
mp_obj:
LD r1,r0,#W_MPENT
CALL @mp_get_bodylen
ST r1,r0,#W_MPBODYLEN
LD r1,r0,#W_MPENT
ADDI r1,r1,#MPOBBODY
LD r2,r0,#W_MPBODYLEN
LD r3,r0,#W_MPTMP2
LD r4,r0,#W_MPDST
LA r5,#MPEND
LD r6,r0,#W_MPSRC
ST r6,r0,#W_MPTMP4
CALL @mp_expand_macro
ST r1,r0,#W_MPDST
LD r1,r0,#W_MPTMP4
ST r1,r0,#W_MPSRC
ST r0,r0,#W_MPBOL
JMP @mp_i_d
mp_copy_id:
LA r4,#MPTMP
LD r5,r0,#W_MPIDLEN
mp_id_ol:
CMP r5,r0
JMP[EQ] @mp_id_od
LDB r1,r4,0
CALL @mp_putc
ADD r4,r4,r13
SUB r5,r5,r13
JMP @mp_id_ol
mp_id_od:
ST r0,r0,#W_MPBOL
mp_i_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ xscan
; mp_xscan: recursively expand a byte span.
;   r1=src r2=len r3=dst r4=end -> r1=new dst
mp_xscan:
ST r15,r14,0
ADD r14,r14,r13
LD r5,r0,#W_MXSRC
ST r5,r14,0
LD r5,r0,#W_MXLEN
ST r5,r14,1
LD r5,r0,#W_MXDST
ST r5,r14,2
LD r5,r0,#W_MXEND
ST r5,r14,3
LD r5,r0,#W_MXPOS
ST r5,r14,4
ADDI r14,r14,5
ST r1,r0,#W_MXSRC
ST r2,r0,#W_MXLEN
ST r3,r0,#W_MXDST
ST r4,r0,#W_MXEND
ST r0,r0,#W_MXPOS
xs_l:
LD r1,r0,#W_MXPOS
LD r2,r0,#W_MXLEN
CMP r1,r2
JMP[GE] @xs_done
LD r1,r0,#W_MXSRC
LD r2,r0,#W_MXPOS
ADD r1,r1,r2
LDB r1,r1,0
ST r1,r0,#W_MPCHAR
MOVI r2,34
CMP r1,r2
JMP[EQ] @xs_lit
MOVI r2,39
CMP r1,r2
JMP[EQ] @xs_lit
MOVI r2,47
CMP r1,r2
JMP[EQ] @xs_slash
; raw string literals are copied atomically without macro expansion
LD r1,r0,#W_MXSRC
LD r2,r0,#W_MXPOS
ADD r1,r1,r2
LD r2,r0,#W_MXSRC
LD r3,r0,#W_MXLEN
ADD r2,r2,r3
CALL @mp_raw_end
CMP r1,r0
JMP[EQ] @xs_not_raw
ST r1,r0,#W_RAWEND
xs_raw_cp:
LD r1,r0,#W_MXSRC
LD r2,r0,#W_MXPOS
ADD r1,r1,r2
LD r2,r0,#W_RAWEND
CMP r1,r2
JMP[GE] @xs_l
CALL @mp_xcopy1
JMP @xs_raw_cp
xs_not_raw:
LD r1,r0,#W_MXSRC
LD r2,r0,#W_MXPOS
ADD r1,r1,r2
LD r2,r0,#W_MXSRC
LD r3,r0,#W_MXLEN
ADD r2,r2,r3
CALL @mp_encprefix
CMP r1,r0
JMP[EQ] @xs_not_pref
MOVI r2,2
CMP r1,r2
JMP[NE] @xs_pref_copy
CALL @mp_xcopy1
xs_pref_copy:
CALL @mp_xcopy1
JMP @xs_l
xs_not_pref:
LD r1,r0,#W_MPCHAR
MOVI r2,92
CMP r1,r2
JMP[NE] @xs_scan_idchk
LD r1,r0,#W_MXSRC
LD r2,r0,#W_MXPOS
ADD r1,r1,r2
LD r2,r0,#W_MXSRC
LD r3,r0,#W_MXLEN
ADD r2,r2,r3
LA r3,#MPTMP
CALL @mp_try_ucn
CMP r2,r0
JMP[NE] @xs_ident
; invalid identifier UCN in an #if/#elif condition: preserve a backslash
; in the main text stream so the lexer diagnoses it
LD r1,r0,#W_MPIFMODE
CMP r1,r0
JMP[EQ] @xs_scan_idchk
MOVI r1,92
CALL @mp_putc
xs_scan_idchk:
LD r1,r0,#W_MPCHAR
CALL @mp_id0
CMP r1,r0
JMP[NE] @xs_ident
CALL @mp_xcopy1
JMP @xs_l
xs_lit:
LD r1,r0,#W_MPCHAR
ST r1,r0,#W_MPQ
CALL @mp_xcopy1
xs_lit_l:
LD r1,r0,#W_MXPOS
LD r2,r0,#W_MXLEN
CMP r1,r2
JMP[GE] @xs_done
LD r2,r0,#W_MXSRC
ADD r2,r2,r1
LDB r2,r2,0
ST r2,r0,#W_MPCHAR
CALL @mp_xcopy1
LD r1,r0,#W_MPCHAR
MOVI r2,92
CMP r1,r2
JMP[EQ] @xs_lit_esc
LD r2,r0,#W_MPQ
CMP r1,r2
JMP[NE] @xs_lit_l
JMP @xs_l
xs_lit_esc:
LD r1,r0,#W_MXPOS
LD r2,r0,#W_MXLEN
CMP r1,r2
JMP[GE] @xs_done
CALL @mp_xcopy1
JMP @xs_lit_l
xs_slash:
LD r1,r0,#W_MXPOS
ADD r2,r1,r13
LD r3,r0,#W_MXLEN
CMP r2,r3
JMP[GE] @xs_char
LD r1,r0,#W_MXSRC
ADD r1,r1,r2
LDB r1,r1,0
MOVI r2,47
CMP r1,r2
JMP[EQ] @xs_lcom
MOVI r2,42
CMP r1,r2
JMP[EQ] @xs_bcom
xs_char:
CALL @mp_xcopy1
JMP @xs_l
xs_lcom:
CALL @mp_xcopy1
CALL @mp_xcopy1
xs_lcom_l:
LD r1,r0,#W_MXPOS
LD r2,r0,#W_MXLEN
CMP r1,r2
JMP[GE] @xs_done
LD r2,r0,#W_MXSRC
ADD r2,r2,r1
LDB r2,r2,0
ST r2,r0,#W_MPCHAR
CALL @mp_xcopy1
LD r1,r0,#W_MPCHAR
MOVI r2,10
CMP r1,r2
JMP[NE] @xs_lcom_l
JMP @xs_l
xs_bcom:
CALL @mp_xcopy1
CALL @mp_xcopy1
xs_bcom_l:
LD r1,r0,#W_MXPOS
LD r2,r0,#W_MXLEN
CMP r1,r2
JMP[GE] @xs_done
LD r2,r0,#W_MXSRC
ADD r2,r2,r1
LDB r2,r2,0
MOVI r3,42
CMP r2,r3
JMP[NE] @xs_bcom_a
; '*' at end of span: no room for '/'
ADD r3,r1,r13
LD r4,r0,#W_MXLEN
CMP r3,r4
JMP[GE] @xs_bcom_a
LD r4,r0,#W_MXSRC
ADD r4,r4,r1
LDB r4,r4,1
MOVI r5,47
CMP r4,r5
JMP[NE] @xs_bcom_a
CALL @mp_xcopy1
CALL @mp_xcopy1
JMP @xs_l
xs_bcom_a:
CALL @mp_xcopy1
JMP @xs_bcom_l
xs_ident:
LA r4,#MPTMP
MOVI r5,0
xs_id_l:
LD r1,r0,#W_MXPOS
LD r2,r0,#W_MXLEN
CMP r1,r2
JMP[GE] @xs_id_end
LD r2,r0,#W_MXSRC
ADD r2,r2,r1
LDB r6,r2,0
ST r6,r0,#W_MPCHAR
MOVI r3,92
CMP r6,r3
JMP[NE] @xs_id_raw
ADD r1,r2,r0
LD r2,r0,#W_MXSRC
LD r3,r0,#W_MXLEN
ADD r2,r2,r3
ADD r3,r4,r0
CALL @mp_try_ucn
CMP r2,r0
JMP[EQ] @xs_id_end
LD r3,r0,#W_MXSRC
SUB r1,r1,r3
ST r1,r0,#W_MXPOS
ADD r4,r4,r2
ADD r5,r5,r2
JMP @xs_id_l
xs_id_raw:
LD r1,r0,#W_MPCHAR
CALL @mp_idc
CMP r1,r0
JMP[EQ] @xs_id_end
LD r2,r0,#W_MPCHAR
STB r2,r4,0
ADD r4,r4,r13
ADD r5,r5,r13
LD r1,r0,#W_MXPOS
ADD r1,r1,r13
ST r1,r0,#W_MXPOS
JMP @xs_id_l
xs_id_end:
ST r5,r0,#W_MPN
ST r5,r0,#W_MPIDLEN
LD r1,r0,#W_MPIFMODE
CMP r1,r0
JMP[EQ] @xs_id_norm
LA r1,#MPTMP
MOVI r2,7
CALL @mp_is_defined
CMP r1,r0
JMP[NE] @xs_defined
xs_id_norm:
LA r1,#MPTMP
LD r2,r0,#W_MPN
CALL @mp_find_name
CMP r1,r0
JMP[EQ] @xs_copy_id
ST r1,r0,#W_MPENT
CALL @mp_ent_index
ST r1,r0,#W_MPTMP2
CALL @mp_ent_disabled
CMP r1,r0
JMP[NE] @xs_copy_id
LD r1,r0,#W_MPENT
LDB r2,r1,5
CMP r2,r0
JMP[EQ] @xs_obj
CALL @xs_skip_ws
LD r1,r0,#W_MXPOS
LD r2,r0,#W_MXLEN
CMP r1,r2
JMP[GE] @xs_copy_id
LD r2,r0,#W_MXSRC
ADD r2,r2,r1
LDB r2,r2,0
MOVI r3,40
CMP r2,r3
JMP[NE] @xs_copy_id
LD r2,r0,#W_MXSRC
ADD r2,r2,r1
ST r2,r0,#W_MPCUR
ST r2,r0,#W_MPSRC
CALL @mp_expand_call
CMP r1,r0
JMP[EQ] @xs_copy_id
ST r1,r0,#W_MPBODYLEN
ST r2,r0,#W_MPBODYPTR
LD r1,r0,#W_MPSRC
LD r2,r0,#W_MXSRC
SUB r1,r1,r2
ST r1,r0,#W_MXPOS
LD r1,r0,#W_MPBODYPTR
LD r2,r0,#W_MPBODYLEN
LD r3,r0,#W_MPTMP2
LD r4,r0,#W_MXDST
LD r5,r0,#W_MXEND
CALL @mp_expand_macro
ST r1,r0,#W_MXDST
CALL @mp_leave_call
JMP @xs_l
xs_obj:
LD r1,r0,#W_MPENT
CALL @mp_get_bodylen
ST r1,r0,#W_MPBODYLEN
LD r1,r0,#W_MPENT
ADDI r1,r1,#MPOBBODY
LD r2,r0,#W_MPBODYLEN
LD r3,r0,#W_MPTMP2
LD r4,r0,#W_MXDST
LD r5,r0,#W_MXEND
CALL @mp_expand_macro
ST r1,r0,#W_MXDST
JMP @xs_l
xs_copy_id:
LA r4,#MPTMP
LD r5,r0,#W_MPIDLEN
xs_cp_l:
CMP r5,r0
JMP[EQ] @xs_l
LDB r1,r4,0
CALL @mp_xputc
ADD r4,r4,r13
SUB r5,r5,r13
JMP @xs_cp_l
xs_done:
LD r1,r0,#W_MXDST
ADDI r14,r14,-5
LD r5,r14,0
ST r5,r0,#W_MXSRC
LD r5,r14,1
ST r5,r0,#W_MXLEN
LD r5,r14,2
ST r5,r0,#W_MXDST
LD r5,r14,3
ST r5,r0,#W_MXEND
LD r5,r14,4
ST r5,r0,#W_MXPOS
SUB r14,r14,r13
LD r15,r14,0
RET

; xs_skip_ws: advance W_MXPOS over spaces/tabs/CR/LF
xs_skip_ws:
ST r15,r14,0
ADD r14,r14,r13
xsw_l:
LD r1,r0,#W_MXPOS
LD r2,r0,#W_MXLEN
CMP r1,r2
JMP[GE] @xsw_d
LD r2,r0,#W_MXSRC
ADD r2,r2,r1
LDB r2,r2,0
MOVI r3,32
CMP r2,r3
JMP[EQ] @xsw_a
MOVI r3,9
CMP r2,r3
JMP[EQ] @xsw_a
MOVI r3,10
CMP r2,r3
JMP[EQ] @xsw_a
MOVI r3,13
CMP r2,r3
JMP[NE] @xsw_d
xsw_a:
ADD r1,r1,r13
ST r1,r0,#W_MXPOS
JMP @xsw_l
xsw_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; xs_defined: W_MXPOS after "defined"; emit 1/0 and consume the operand
xs_defined:
CALL @xs_skip_ws
ST r0,r0,#W_MPTMP3
LD r1,r0,#W_MXPOS
LD r2,r0,#W_MXLEN
CMP r1,r2
JMP[GE] @xs_def_zero
LD r2,r0,#W_MXSRC
ADD r2,r2,r1
LDB r2,r2,0
MOVI r3,40
CMP r2,r3
JMP[NE] @xs_def_name
MOVI r3,1
ST r3,r0,#W_MPTMP3
ADD r1,r1,r13
ST r1,r0,#W_MXPOS
CALL @xs_skip_ws
xs_def_name:
LA r4,#MPTMP
MOVI r5,0
xs_def_l:
LD r1,r0,#W_MXPOS
LD r2,r0,#W_MXLEN
CMP r1,r2
JMP[GE] @xs_def_end
LD r2,r0,#W_MXSRC
ADD r2,r2,r1
LDB r6,r2,0
ST r6,r0,#W_MPCHAR
MOVI r3,92
CMP r6,r3
JMP[NE] @xs_def_raw
ADD r1,r2,r0
LD r2,r0,#W_MXSRC
LD r3,r0,#W_MXLEN
ADD r2,r2,r3
ADD r3,r4,r0
CALL @mp_try_ucn
CMP r2,r0
JMP[EQ] @xs_def_baducn
LD r3,r0,#W_MXSRC
SUB r1,r1,r3
ST r1,r0,#W_MXPOS
ADD r4,r4,r2
ADD r5,r5,r2
JMP @xs_def_l
xs_def_baducn:
; preserve invalid UCN in defined(...) for the lexer to reject
MOVI r1,92
CALL @mp_putc
JMP @xs_def_end
xs_def_raw:
LD r1,r0,#W_MPCHAR
CALL @mp_idc
CMP r1,r0
JMP[EQ] @xs_def_end
LD r2,r0,#W_MPCHAR
STB r2,r4,0
ADD r4,r4,r13
ADD r5,r5,r13
LD r1,r0,#W_MXPOS
ADD r1,r1,r13
ST r1,r0,#W_MXPOS
JMP @xs_def_l
xs_def_end:
ST r5,r0,#W_MPN
CALL @xs_skip_ws
LD r1,r0,#W_MPTMP3
CMP r1,r0
JMP[EQ] @xs_def_lookup
LD r1,r0,#W_MXPOS
LD r2,r0,#W_MXLEN
CMP r1,r2
JMP[GE] @xs_def_lookup
LD r2,r0,#W_MXSRC
ADD r2,r2,r1
LDB r2,r2,0
MOVI r3,41
CMP r2,r3
JMP[NE] @xs_def_lookup
ADD r1,r1,r13
ST r1,r0,#W_MXPOS
xs_def_lookup:
LA r1,#MPTMP
LD r2,r0,#W_MPN
CALL @mp_find_name
CMP r1,r0
JMP[EQ] @xs_def_zero
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @xs_def_zero
MOVI r1,49
JMP @xs_def_emit
xs_def_zero:
MOVI r1,48
xs_def_emit:
CALL @mp_xputc
JMP @xs_l

; mp_is_defined: r1=name ptr r2=len -> 1 if the name is "defined"
mp_is_defined:
MOVI r3,7
CMP r2,r3
JMP[NE] @midf_n
LA r3,@mp_s_defined
SHL r3,r3,2
MOVI r4,0
midf_l:
CMP r4,r2
JMP[GE] @midf_y
ADD r5,r1,r4
LDB r5,r5,0
ADD r6,r3,r4
LDB r6,r6,0
CMP r5,r6
JMP[NE] @midf_n
ADD r4,r4,r13
JMP @midf_l
midf_y:
MOVI r1,1
RET
midf_n:
MOVI r1,0
RET

; mp_xcopy1: copy the byte at W_MXSRC+W_MXPOS, advance W_MXPOS
mp_xcopy1:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MXSRC
LD r2,r0,#W_MXPOS
ADD r1,r1,r2
LDB r1,r1,0
CALL @mp_xputc
LD r1,r0,#W_MXPOS
ADD r1,r1,r13
ST r1,r0,#W_MXPOS
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_xputc: r1=char -> append to W_MXDST while < W_MXEND
mp_xputc:
LD r2,r0,#W_MXDST
LD r3,r0,#W_MXEND
CMP r2,r3
JMP[GE] @xpc_d
STB r1,r2,0
ADD r2,r2,r13
ST r2,r0,#W_MXDST
xpc_d:
RET

; mp_expand_line: expand macros in the current #line directive arguments.
; W_MPCUR is just after the directive word; W_MPI points at '#'.
mp_expand_line:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MPCUR
ST r1,r14,0
ADD r14,r14,r13
; emit canonical "#line "
MOVI r1,35
CALL @mp_putc
MOVI r1,108
CALL @mp_putc
MOVI r1,105
CALL @mp_putc
MOVI r1,110
CALL @mp_putc
MOVI r1,101
CALL @mp_putc
MOVI r1,32
CALL @mp_putc
MOVI r2,0
mel_len_l:
ADDI r3,r14,-1
LD r1,r3,0
ADD r4,r1,r2
LDB r4,r4,0
CMP r4,r0
JMP[EQ] @mel_len_done
MOVI r5,10
CMP r4,r5
JMP[EQ] @mel_len_done
ADD r2,r2,r13
JMP @mel_len_l
mel_len_done:
ADD r4,r1,r2
ST r4,r14,0
ADD r14,r14,r13
ADDI r3,r14,-2
LD r1,r3,0
LD r3,r0,#W_MPDST
LA r4,#MPEND
CALL @mp_xscan
ST r1,r0,#W_MPDST
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_MPSRC
CALL @mp_copy_line
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ directives
mp_directive:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MPSRC
ST r1,r0,#W_MPI
CALL @mp_dir_reset
LA r2,@mp_s_define
CALL @mp_match_word
CMP r1,r0
JMP[NE] @mp_dir_define
CALL @mp_dir_reset
LA r2,@mp_s_undef
CALL @mp_match_word
CMP r1,r0
JMP[NE] @mp_dir_undef
CALL @mp_dir_reset
LA r2,@mp_s_line
CALL @mp_match_word
CMP r1,r0
JMP[NE] @mp_dir_line
CALL @mp_dir_reset
LA r2,@mp_s_ifdef
CALL @mp_match_word
CMP r1,r0
JMP[NE] @mp_dir_ifdef
CALL @mp_dir_reset
LA r2,@mp_s_ifndef
CALL @mp_match_word
CMP r1,r0
JMP[NE] @mp_dir_ifndef
CALL @mp_dir_reset
LA r2,@mp_s_if
CALL @mp_match_word
CMP r1,r0
JMP[NE] @mp_dir_if
CALL @mp_dir_reset
LA r2,@mp_s_elif
CALL @mp_match_word
CMP r1,r0
JMP[NE] @mp_dir_elif
CALL @mp_dir_reset
LA r2,@mp_s_else
CALL @mp_match_word
CMP r1,r0
JMP[NE] @mp_dir_else
CALL @mp_dir_reset
LA r2,@mp_s_endif
CALL @mp_match_word
CMP r1,r0
JMP[NE] @mp_dir_endif
JMP @mp_dir_copy
mp_dir_reset:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MPI
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
CALL @mp_skipsp
SUB r14,r14,r13
LD r15,r14,0
RET
mp_dir_line:
LD r1,r0,#W_MPIFSKIP
CMP r1,r0
JMP[NE] @mp_dir_copy
CALL @mp_expand_line
JMP @mp_dir_ret
mp_dir_define:
LD r1,r0,#W_MPIFSKIP
CMP r1,r0
JMP[NE] @mp_dir_eat
CALL @mp_skipsp
CALL @mp_read_word
LD r1,r0,#W_MPN
CMP r1,r0
JMP[EQ] @mp_dir_eat
; entry name area is 32 bytes (offsets 8..39); ignore over-long names
MOVI r2,32
CMP r1,r2
JMP[GT] @mp_dir_eat
LD r1,r0,#W_MPCUR
LDB r1,r1,0
MOVI r2,40
CMP r1,r2
JMP[NE] @mp_dir_defobj
CALL @mp_define_func
JMP @mp_dir_eat
mp_dir_defobj:
CALL @mp_define_obj
JMP @mp_dir_eat
mp_dir_undef:
LD r1,r0,#W_MPIFSKIP
CMP r1,r0
JMP[NE] @mp_dir_eat
CALL @mp_skipsp
CALL @mp_read_word
LD r2,r0,#W_MPN
CMP r2,r0
JMP[EQ] @mp_dir_eat
LA r1,#MPTMP
CALL @mp_find_name
CMP r1,r0
JMP[EQ] @mp_dir_eat
STB r0,r1,0
JMP @mp_dir_eat
mp_dir_ifdef:
CALL @mp_skipsp
CALL @mp_read_word
CALL @mp_defined_value
ST r1,r0,#W_MPTMP3
CALL @mp_if_push
CALL @mp_emit_if_prefix
LD r1,r0,#W_MPTMP3
CALL @mp_emit_cond_digit
CALL @mp_dir_eat
JMP @mp_dir_ret
mp_dir_ifndef:
CALL @mp_skipsp
CALL @mp_read_word
CALL @mp_defined_value
MOVI r2,1
SUB r1,r2,r1
ST r1,r0,#W_MPTMP3
CALL @mp_if_push
CALL @mp_emit_if_prefix
LD r1,r0,#W_MPTMP3
CALL @mp_emit_cond_digit
CALL @mp_dir_eat
JMP @mp_dir_ret
mp_dir_if:
CALL @mp_expand_condline
CALL @mp_cond_from_buf
CALL @mp_if_push
CALL @mp_emit_if_prefix
CALL @mp_emit_condbuf
CALL @mp_dir_eat
JMP @mp_dir_ret
mp_dir_elif:
CALL @mp_expand_condline
CALL @mp_cond_from_buf
ST r1,r0,#W_MPTMP3
CALL @mp_if_elif
CALL @mp_emit_elif_prefix
CALL @mp_emit_condbuf
CALL @mp_dir_eat
JMP @mp_dir_ret
mp_dir_else:
CALL @mp_if_else
CALL @mp_dir_copy
JMP @mp_dir_ret
mp_dir_endif:
CALL @mp_if_pop
CALL @mp_dir_copy
JMP @mp_dir_ret
mp_dir_eat:
CALL @mp_eatline
JMP @mp_dir_ret
mp_dir_copy:
LD r1,r0,#W_MPI
ST r1,r0,#W_MPSRC
CALL @mp_copy_line
mp_dir_ret:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_read_word: read identifier at W_MPCUR into MPTMP, W_MPN=len
mp_read_word:
ST r15,r14,0
ADD r14,r14,r13
LA r4,#MPTMP
MOVI r5,0
mp_rw_l:
LD r1,r0,#W_MPCUR
LDB r6,r1,0
MOVI r2,92
CMP r6,r2
JMP[NE] @mp_rw_raw
MOVI r2,0
ADD r3,r4,r0
CALL @mp_try_ucn
CMP r2,r0
JMP[EQ] @mp_rw_baducn
ADD r4,r4,r2
ADD r5,r5,r2
ST r1,r0,#W_MPCUR
JMP @mp_rw_l
mp_rw_raw:
LD r1,r0,#W_MPCUR
LDB r1,r1,0
CALL @mp_idc
CMP r1,r0
JMP[EQ] @mrw_d
LD r1,r0,#W_MPCUR
LDB r1,r1,0
STB r1,r4,0
ADD r4,r4,r13
ADD r5,r5,r13
LD r1,r0,#W_MPCUR
ADD r1,r1,r13
ST r1,r0,#W_MPCUR
JMP @mp_rw_l
mp_rw_baducn:
; preserve an invalid backslash escape for the lexer to diagnose
MOVI r1,92
CALL @mp_putc
JMP @mrw_d
mrw_d:
ST r5,r0,#W_MPN
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_defined_value: MPTMP/W_MPN -> r1=1 if defined and active
mp_defined_value:
ST r15,r14,0
ADD r14,r14,r13
LA r1,#MPTMP
LD r2,r0,#W_MPN
CALL @mp_find_name
CMP r1,r0
JMP[EQ] @mdv_n
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @mdv_n
MOVI r1,1
JMP @mdv_d
mdv_n:
MOVI r1,0
mdv_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_eatline: consume the physical line from W_MPSRC (including backslash
; continuations) and emit one newline.
mp_eatline:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MPSRC
mel_l:
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @mel_eof
MOVI r3,10
CMP r2,r3
JMP[EQ] @mel_nl
MOVI r3,92
CMP r2,r3
JMP[NE] @mel_adv
LDB r3,r1,1
MOVI r4,10
CMP r3,r4
JMP[EQ] @mel_skip2
MOVI r4,13
CMP r3,r4
JMP[NE] @mel_adv
; backslash CRLF?
LDB r4,r1,2
MOVI r5,10
CMP r4,r5
JMP[EQ] @mel_skip3
mel_skip2:
ADD r1,r1,r13
ADD r1,r1,r13
JMP @mel_l
mel_skip3:
ADD r1,r1,r13
ADD r1,r1,r13
ADD r1,r1,r13
JMP @mel_l
mel_adv:
ADD r1,r1,r13
JMP @mel_l
mel_nl:
ADD r1,r1,r13
ST r1,r0,#W_MPSRC
JMP @mel_put
mel_eof:
ST r1,r0,#W_MPSRC
mel_put:
MOVI r1,10
CALL @mp_putc
MOVI r1,1
ST r1,r0,#W_MPBOL
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_expand_condline: expand the rest of the directive line into MPIFBUF
; using if-mode (defined() substituted); returns r1=buffer length.
mp_expand_condline:
ST r15,r14,0
ADD r14,r14,r13
; length until newline or NUL
LD r1,r0,#W_MPCUR
MOVI r2,0
mec_len_l:
ADD r3,r1,r2
LDB r3,r3,0
CMP r3,r0
JMP[EQ] @mec_len_d
MOVI r4,10
CMP r3,r4
JMP[EQ] @mec_len_d
ADD r2,r2,r13
JMP @mec_len_l
mec_len_d:
ST r2,r0,#W_MPTMP2
LD r1,r0,#W_MPSRC
ST r1,r0,#W_MPTMP4
MOVI r1,1
ST r1,r0,#W_MPIFMODE
LD r1,r0,#W_MPCUR
LD r2,r0,#W_MPTMP2
LA r3,#MPIFBUF
LA r4,#MPIFBUF
ADDI r4,r4,#MPIFBUFSZ
CALL @mp_xscan
ST r0,r0,#W_MPIFMODE
LD r2,r0,#W_MPTMP4
ST r2,r0,#W_MPSRC
LA r2,#MPIFBUF
SUB r1,r1,r2
ST r1,r0,#W_MPIFBUFLEN
; NUL terminate
ADD r2,r2,r1
STB r0,r2,0
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_cond_from_buf: r1=len -> r1=0/1 (small evaluator for skip tracking)
mp_cond_from_buf:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MPIFBUFLEN
LA r10,#MPIFBUF
MOVI r4,0
mcf_l:
CMP r4,r1
JMP[GE] @mcf_zero
ADD r5,r10,r4
LDB r5,r5,0
MOVI r6,32
CMP r5,r6
JMP[EQ] @mcf_l_a
MOVI r6,9
CMP r5,r6
JMP[EQ] @mcf_l_a
MOVI r6,13
CMP r5,r6
JMP[EQ] @mcf_l_a
JMP @mcf_body
mcf_l_a:
ADD r4,r4,r13
JMP @mcf_l
mcf_body:
ST r4,r0,#W_MPTMP2
; trim end
mcf_r:
CMP r1,r4
JMP[LE] @mcf_zero
ADDI r5,r1,-1
ADD r6,r10,r5
LDB r6,r6,0
MOVI r7,32
CMP r6,r7
JMP[EQ] @mcf_r_a
MOVI r7,9
CMP r6,r7
JMP[EQ] @mcf_r_a
MOVI r7,13
CMP r6,r7
JMP[NE] @mcf_shape
mcf_r_a:
SUB r1,r1,r13
JMP @mcf_r
mcf_shape:
ST r0,r0,#W_MPTMP3
ADD r5,r10,r4
LDB r5,r5,0
MOVI r6,33
CMP r5,r6
JMP[NE] @mcf_value
MOVI r6,1
ST r6,r0,#W_MPTMP3
ADD r4,r4,r13
CMP r4,r1
JMP[GE] @mcf_zero
mcf_value:
; classify a single token: 0/false, a numeric token, or an undefined
; identifier (which evaluates to 0 in #if)
ADD r7,r1,r0
SUB r7,r7,r4
CMP r7,r0
JMP[EQ] @mcf_zero
ADD r5,r10,r4
LDB r5,r5,0
MOVI r6,48
CMP r5,r6
JMP[LT] @mcf_ident_chk
MOVI r6,58
CMP r5,r6
JMP[GE] @mcf_ident_chk
; numeric token: exactly "0" is false, everything else is true
MOVI r6,48
CMP r5,r6
JMP[NE] @mcf_one
MOVI r6,1
CMP r7,r6
JMP[NE] @mcf_one
JMP @mcf_zero
mcf_ident_chk:
MOVI r6,95
CMP r5,r6
JMP[EQ] @mcf_ident
MOVI r6,65
CMP r5,r6
JMP[LT] @mcf_lower
MOVI r6,91
CMP r5,r6
JMP[LT] @mcf_ident
mcf_lower:
MOVI r6,97
CMP r5,r6
JMP[LT] @mcf_one
MOVI r6,123
CMP r5,r6
JMP[LT] @mcf_ident
JMP @mcf_one
mcf_ident:
MOVI r8,0
mcf_il:
CMP r8,r7
JMP[GE] @mcf_zero
ADD r9,r10,r4
ADD r9,r9,r8
LDB r1,r9,0
CALL @mp_idc
CMP r1,r0
JMP[EQ] @mcf_one
ADD r8,r8,r13
JMP @mcf_il
mcf_one:
MOVI r1,1
JMP @mcf_inv
mcf_zero:
MOVI r1,0
mcf_inv:
LD r2,r0,#W_MPTMP3
CMP r2,r0
JMP[EQ] @mcf_d
MOVI r2,1
SUB r1,r2,r1
mcf_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_emit_if_prefix / mp_emit_elif_prefix
mp_emit_if_prefix:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,35
CALL @mp_putc
MOVI r1,105
CALL @mp_putc
MOVI r1,102
CALL @mp_putc
MOVI r1,32
CALL @mp_putc
SUB r14,r14,r13
LD r15,r14,0
RET
mp_emit_elif_prefix:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,35
CALL @mp_putc
MOVI r1,101
CALL @mp_putc
MOVI r1,108
CALL @mp_putc
MOVI r1,105
CALL @mp_putc
MOVI r1,102
CALL @mp_putc
MOVI r1,32
CALL @mp_putc
SUB r14,r14,r13
LD r15,r14,0
RET
mp_emit_cond_digit:
; r1 = condition
ST r15,r14,0
ADD r14,r14,r13
ADDI r1,r1,48
CALL @mp_putc
SUB r14,r14,r13
LD r15,r14,0
RET
mp_emit_condbuf:
ST r15,r14,0
ADD r14,r14,r13
LA r4,#MPIFBUF
LD r5,r0,#W_MPIFBUFLEN
mecb_l:
CMP r5,r0
JMP[EQ] @mecb_d
LDB r1,r4,0
CALL @mp_putc
ADD r4,r4,r13
SUB r5,r5,r13
JMP @mecb_l
mecb_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ cond stack
; mp_if_push: r1=condition
mp_if_push:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MPTMP2
LD r2,r0,#W_MPIFDEP
MOVI r3,#MPIFMAX
CMP r2,r3
JMP[GE] @mip_over
MOVI r3,3
MUL r4,r2,r3
LA r5,#MPIFSTK
ADD r5,r5,r4
LD r6,r0,#W_MPIFSKIP
ST r6,r5,0
LD r7,r0,#W_MPTMP2
ST r7,r5,1
MOVI r8,1
SUB r8,r8,r7
BOOL.14 r8,r6,r8
ST r8,r5,2
ST r8,r0,#W_MPIFSKIP
ADD r2,r2,r13
ST r2,r0,#W_MPIFDEP
JMP @mip_d
mip_over:
MOVI r1,1
ST r1,r0,#W_MPIFSKIP
mip_d:
SUB r14,r14,r13
LD r15,r14,0
RET

mp_if_else:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_MPIFDEP
CMP r2,r0
JMP[EQ] @mie_d
ADDI r2,r2,-1
MOVI r3,3
MUL r4,r2,r3
LA r5,#MPIFSTK
ADD r5,r5,r4
LD r6,r5,0
LD r7,r5,1
CMP r6,r0
JMP[NE] @mie_skip
CMP r7,r0
JMP[NE] @mie_skip
MOVI r8,0
JMP @mie_set
mie_skip:
MOVI r8,1
mie_set:
ST r8,r5,2
ST r8,r0,#W_MPIFSKIP
MOVI r8,1
ST r8,r5,1
mie_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_if_elif: condition in W_MPTMP3
mp_if_elif:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_MPIFDEP
CMP r2,r0
JMP[EQ] @miel_d
ADDI r2,r2,-1
MOVI r3,3
MUL r4,r2,r3
LA r5,#MPIFSTK
ADD r5,r5,r4
LD r6,r5,0
LD r7,r5,1
CMP r6,r0
JMP[NE] @miel_skip
CMP r7,r0
JMP[NE] @miel_skip
LD r1,r0,#W_MPTMP3
MOVI r8,1
SUB r8,r8,r1
BOOL.14 r8,r6,r8
JMP @miel_set
miel_skip:
MOVI r8,1
miel_set:
ST r8,r5,2
ST r8,r0,#W_MPIFSKIP
LD r1,r0,#W_MPTMP3
BOOL.14 r7,r7,r1
ST r7,r5,1
miel_d:
SUB r14,r14,r13
LD r15,r14,0
RET

mp_if_pop:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_MPIFDEP
CMP r2,r0
JMP[EQ] @mipop_d
ADDI r2,r2,-1
ST r2,r0,#W_MPIFDEP
CMP r2,r0
JMP[EQ] @mipop_zero
MOVI r3,3
MUL r4,r2,r3
LA r5,#MPIFSTK
ADD r5,r5,r4
LD r6,r5,0
ST r6,r0,#W_MPIFSKIP
JMP @mipop_d
mipop_zero:
ST r0,r0,#W_MPIFSKIP
mipop_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ expansion
; mp_expand_macro: r1=src r2=len r3=entry index r4=dst r5=end -> r1=new dst
; Locks the entry while the replacement is rescanned (blue paint).
mp_expand_macro:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ST r2,r14,1
ST r3,r14,2
ST r4,r14,3
ST r5,r14,4
ADDI r14,r14,6
LA r6,#MPDIS
ADD r6,r6,r3
LDB r7,r6,0
ADD r7,r7,r13
STB r7,r6,0
ADDI r8,r14,-6
LD r1,r8,0
LD r2,r8,1
LD r3,r8,3
LD r4,r8,4
CALL @mp_xscan
ADDI r8,r14,-6
ST r1,r8,5
LD r3,r8,2
LA r6,#MPDIS
ADD r6,r6,r3
LDB r7,r6,0
SUB r7,r7,r13
STB r7,r6,0
LD r1,r8,5
ADDI r14,r14,-6
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_leave_call: drop one function-substitution depth
mp_leave_call:
LD r1,r0,#W_MPDEPTH
SUB r1,r1,r13
ST r1,r0,#W_MPDEPTH
RET

; mp_expand_call: W_MPENT entry, W_MPMPSUB buffer, W_MPSRC at '('.
; On success returns r1=substituted length, r2=buffer base, W_MPSRC after
; the closing ')' and W_MPDEPTH left incremented until mp_leave_call.
; On failure returns r1=0 with the depth restored.
mp_expand_call:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MPDEPTH
MOVI r2,#MPDEPTHMAX
CMP r1,r2
JMP[GE] @mec_fail
ADD r1,r1,r13
ST r1,r0,#W_MPDEPTH
ADDI r2,r1,-1
MOVI r3,#MPSUBSZ
MUL r2,r2,r3
LA r3,#MPSUB
ADD r2,r3,r2
ST r2,r0,#W_MPMPSUB
ST r0,r0,#W_MPARGN
ST r0,r0,#W_MPARGL
ST r0,r0,#W_MPTMP3
LD r1,r0,#W_MPSRC
ADD r1,r1,r13
ST r1,r0,#W_MPSRC
; zero-parameter macro: accept "()" with optional spaces
LD r2,r0,#W_MPENT
LDB r2,r2,1
SHL r2,r2,25
SHR r2,r2,25
CMP r2,r0
JMP[NE] @mec_arg_l
mec_zsp:
LD r1,r0,#W_MPSRC
LDB r2,r1,0
MOVI r3,32
CMP r2,r3
JMP[EQ] @mec_zsp_a
MOVI r3,9
CMP r2,r3
JMP[NE] @mec_zchk
mec_zsp_a:
ADD r1,r1,r13
ST r1,r0,#W_MPSRC
JMP @mec_zsp
mec_zchk:
MOVI r3,41
CMP r2,r3
JMP[NE] @mec_arg_l
ADD r1,r1,r13
ST r1,r0,#W_MPSRC
ST r0,r0,#W_MPARGN
JMP @mec_sub
mec_arg_l:
LD r1,r0,#W_MPSRC
LDB r1,r1,0
MOVI r2,82
CMP r1,r2
JMP[EQ] @mec_arg_rawchk
MOVI r2,76
CMP r1,r2
JMP[EQ] @mec_arg_rawchk
MOVI r2,85
CMP r1,r2
JMP[EQ] @mec_arg_rawchk
MOVI r2,117
CMP r1,r2
JMP[EQ] @mec_arg_rawchk
JMP @mec_arg_norm
mec_arg_rawchk:
; raw string token only at a token boundary (previous byte not idc)
LD r3,r0,#W_MPSRC
ADDI r4,r3,-1
LDB r1,r4,0
CALL @mp_idc
CMP r1,r0
JMP[NE] @mec_arg_norm
LD r1,r0,#W_MPSRC
MOVI r2,0
CALL @mp_raw_end
CMP r1,r0
JMP[EQ] @mec_arg_norm
ST r1,r0,#W_RAWEND
mec_arg_raw_l:
LD r1,r0,#W_MPSRC
LD r2,r0,#W_RAWEND
CMP r1,r2
JMP[GE] @mec_arg_l
CALL @mpe_put_arg
JMP @mec_arg_raw_l
mec_arg_norm:
LD r1,r0,#W_MPSRC
LDB r1,r1,0
CMP r1,r0
JMP[EQ] @mec_fail
MOVI r2,34
CMP r1,r2
JMP[EQ] @mec_str
MOVI r2,39
CMP r1,r2
JMP[EQ] @mec_chr
MOVI r2,40
CMP r1,r2
JMP[EQ] @mec_open
MOVI r2,41
CMP r1,r2
JMP[EQ] @mec_close
MOVI r2,44
CMP r1,r2
JMP[EQ] @mec_comma
MOVI r2,47
CMP r1,r2
JMP[EQ] @mec_slash
CALL @mpe_put_arg
JMP @mec_arg_l
mec_slash:
LD r1,r0,#W_MPSRC
ADD r1,r1,r13
LDB r2,r1,0
MOVI r3,42
CMP r2,r3
JMP[EQ] @mec_bcom
MOVI r3,47
CMP r2,r3
JMP[EQ] @mec_lcom
CALL @mpe_put_arg
JMP @mec_arg_l
mec_lcom:
CALL @mpe_put_arg
CALL @mpe_put_arg
mec_lcom_l:
LD r1,r0,#W_MPSRC
LDB r1,r1,0
CMP r1,r0
JMP[EQ] @mec_fail
ST r1,r0,#W_MPCHAR
CALL @mpe_put_arg
LD r1,r0,#W_MPCHAR
MOVI r2,10
CMP r1,r2
JMP[NE] @mec_lcom_l
JMP @mec_arg_l
mec_bcom:
CALL @mpe_put_arg
CALL @mpe_put_arg
mec_bcom_l:
LD r1,r0,#W_MPSRC
LDB r1,r1,0
CMP r1,r0
JMP[EQ] @mec_fail
ST r1,r0,#W_MPCHAR
CALL @mpe_put_arg
LD r1,r0,#W_MPCHAR
MOVI r2,42
CMP r1,r2
JMP[NE] @mec_bcom_l
LD r1,r0,#W_MPSRC
LDB r2,r1,0
MOVI r3,47
CMP r2,r3
JMP[NE] @mec_bcom_l
CALL @mpe_put_arg
JMP @mec_arg_l
mec_open:
LD r2,r0,#W_MPTMP3
ADD r2,r2,r13
ST r2,r0,#W_MPTMP3
CALL @mpe_put_arg
JMP @mec_arg_l
mec_close:
LD r2,r0,#W_MPTMP3
CMP r2,r0
JMP[NE] @mec_close_in
LD r1,r0,#W_MPSRC
ADD r1,r1,r13
ST r1,r0,#W_MPSRC
CALL @mpe_finish
LD r1,r0,#W_MPARGN
ADD r1,r1,r13
ST r1,r0,#W_MPARGN
JMP @mec_sub
mec_close_in:
SUB r2,r2,r13
ST r2,r0,#W_MPTMP3
CALL @mpe_put_arg
JMP @mec_arg_l
mec_comma:
LD r2,r0,#W_MPTMP3
CMP r2,r0
JMP[NE] @mec_cp_comma
LD r1,r0,#W_MPSRC
ADD r1,r1,r13
ST r1,r0,#W_MPSRC
CALL @mpe_finish
LD r2,r0,#W_MPARGN
ADD r2,r2,r13
MOVI r3,#MPPARAMMAX
CMP r2,r3
JMP[GE] @mec_fail
ST r2,r0,#W_MPARGN
ST r0,r0,#W_MPARGL
JMP @mec_arg_l
mec_cp_comma:
CALL @mpe_put_arg
JMP @mec_arg_l
mec_str:
MOVI r2,34
CALL @mpe_lit
JMP @mec_arg_l
mec_chr:
MOVI r2,39
CALL @mpe_lit
JMP @mec_arg_l
mec_sub:
CALL @mpe_sub
CMP r1,r0
JMP[EQ] @mec_fail2
LD r1,r0,#W_MPOUTL
LD r2,r0,#W_MPMPSUB
JMP @mec_d
mec_fail2:
CALL @mp_leave_call
MOVI r1,0
JMP @mec_d
mec_fail:
CALL @mp_leave_call
MOVI r1,0
mec_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mpe_put_arg: append the char at W_MPSRC to the current argument
mpe_put_arg:
LD r1,r0,#W_MPSRC
LDB r1,r1,0
LD r2,r0,#W_MPARGL
MOVI r3,#MPARGSTEP
CMP r2,r3
JMP[GE] @mpa_adv
LD r3,r0,#W_MPARGN
MOVI r4,#MPARGSTEP
MUL r3,r3,r4
LA r4,#MPARG
ADD r3,r4,r3
ADD r3,r3,r2
STB r1,r3,0
ADD r2,r2,r13
ST r2,r0,#W_MPARGL
mpa_adv:
LD r1,r0,#W_MPSRC
ADD r1,r1,r13
ST r1,r0,#W_MPSRC
RET

; mpe_lit: copy a string/char literal (r2=quote) into the current argument
mpe_lit:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,#W_MPQ
CALL @mpe_put_arg
mpe_lit_l:
LD r1,r0,#W_MPSRC
LDB r1,r1,0
CMP r1,r0
JMP[EQ] @mpe_lit_d
ST r1,r0,#W_MPCHAR
CALL @mpe_put_arg
LD r1,r0,#W_MPCHAR
MOVI r2,92
CMP r1,r2
JMP[NE] @mpe_lit_q
CALL @mpe_put_arg
JMP @mpe_lit_l
mpe_lit_q:
LD r2,r0,#W_MPQ
CMP r1,r2
JMP[NE] @mpe_lit_l
mpe_lit_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mpe_finish: trim the current argument and record ptr/len
mpe_finish:
LD r2,r0,#W_MPARGN
MOVI r3,#MPARGSTEP
MUL r3,r2,r3
LA r4,#MPARG
ADD r4,r4,r3
LD r5,r0,#W_MPARGL
mpe_fin_r:
CMP r5,r0
JMP[EQ] @mpe_fin_l
ADDI r6,r5,-1
ADD r6,r4,r6
LDB r6,r6,0
MOVI r7,32
CMP r6,r7
JMP[EQ] @mpe_fin_rd
MOVI r7,9
CMP r6,r7
JMP[EQ] @mpe_fin_rd
MOVI r7,10
CMP r6,r7
JMP[EQ] @mpe_fin_rd
MOVI r7,13
CMP r6,r7
JMP[NE] @mpe_fin_l
mpe_fin_rd:
SUB r5,r5,r13
JMP @mpe_fin_r
mpe_fin_l:
CMP r5,r0
JMP[EQ] @mpe_fin_store
LDB r6,r4,0
MOVI r7,32
CMP r6,r7
JMP[EQ] @mpe_fin_ld
MOVI r7,9
CMP r6,r7
JMP[EQ] @mpe_fin_ld
MOVI r7,10
CMP r6,r7
JMP[EQ] @mpe_fin_ld
MOVI r7,13
CMP r6,r7
JMP[NE] @mpe_fin_store
mpe_fin_ld:
ADD r4,r4,r13
SUB r5,r5,r13
JMP @mpe_fin_l
mpe_fin_store:
SHL r2,r2,3
LA r3,#MPARGV
ADD r3,r3,r2
ST r4,r3,0
ST r5,r3,1
RET

; mp_arg_get: r1=index -> r1=ptr r2=len
mp_arg_get:
SHL r2,r1,3
LA r3,#MPARGV
ADD r2,r3,r2
LD r1,r2,0
LD r2,r2,1
RET

; mp_sub_putc: r1=char -> append to the current substitution buffer
mp_sub_putc:
LD r2,r0,#W_MPOUTL
MOVI r3,#MPSUBSZ
CMP r2,r3
JMP[GE] @msp_d
LD r3,r0,#W_MPMPSUB
ADD r3,r3,r2
STB r1,r3,0
ADD r2,r2,r13
ST r2,r0,#W_MPOUTL
msp_d:
RET

; mp_sub_trim: drop trailing spaces/tabs from the substitution buffer
mp_sub_trim:
LD r2,r0,#W_MPOUTL
mst_l:
CMP r2,r0
JMP[EQ] @mst_d
ADDI r3,r2,-1
LD r4,r0,#W_MPMPSUB
ADD r4,r4,r3
LDB r4,r4,0
MOVI r5,32
CMP r4,r5
JMP[EQ] @mst_dec
MOVI r5,9
CMP r4,r5
JMP[NE] @mst_d
mst_dec:
SUB r2,r2,r13
JMP @mst_l
mst_d:
ST r2,r0,#W_MPOUTL
RET

; mp_param_find: r1=name ptr r2=len -> r1=index or -1
mp_param_find:
ST r1,r0,#W_MPK
ST r2,r0,#W_MPN
MOVI r3,0
ppf_l:
LD r4,r0,#W_MPENT
LDB r4,r4,1
CMP r3,r4
JMP[GE] @ppf_n
MOVI r5,#MPPARAMSZ
MUL r5,r3,r5
LD r4,r0,#W_MPENT
ADD r5,r4,r5
ADDI r5,r5,#MPPARAMOFF
LDB r6,r5,0
LD r7,r0,#W_MPN
CMP r6,r7
JMP[NE] @ppf_next
LD r7,r0,#W_MPK
MOVI r8,0
ppf_c:
CMP r8,r6
JMP[GE] @ppf_y
ADD r9,r5,r8
ADDI r9,r9,1
LDB r9,r9,0
ADD r10,r7,r8
LDB r10,r10,0
CMP r9,r10
JMP[NE] @ppf_next
ADD r8,r8,r13
JMP @ppf_c
ppf_next:
ADD r3,r3,r13
JMP @ppf_l
ppf_y:
ADD r1,r3,r0
JMP @ppf_d
ppf_n:
LA r1,0xFFFFFFFF
ppf_d:
RET

; mp_emit_arg: r1=index -> append argument text to the substitution buffer
mp_emit_arg:
ST r15,r14,0
ADD r14,r14,r13
CALL @mp_arg_get
ST r1,r0,#W_MPK
ST r2,r0,#W_MPN
mp_ea_l:
LD r2,r0,#W_MPN
CMP r2,r0
JMP[EQ] @mp_ea_d
LD r1,r0,#W_MPK
LDB r1,r1,0
CALL @mp_sub_putc
LD r1,r0,#W_MPK
ADD r1,r1,r13
ST r1,r0,#W_MPK
LD r2,r0,#W_MPN
SUB r2,r2,r13
ST r2,r0,#W_MPN
JMP @mp_ea_l
mp_ea_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_is_va: r1=ptr r2=len -> 1 if the name is __VA_ARGS__
mp_is_va:
ST r15,r14,0
ADD r14,r14,r13
MOVI r3,11
CMP r2,r3
JMP[NE] @miv_n
ST r1,r0,#W_MPENT2
LA r3,@mp_s_va
SHL r3,r3,2
MOVI r4,0
miv_l:
CMP r4,r2
JMP[GE] @miv_y
LD r5,r0,#W_MPENT2
ADD r5,r5,r4
LDB r5,r5,0
ADD r6,r3,r4
LDB r6,r6,0
CMP r5,r6
JMP[NE] @miv_n
ADD r4,r4,r13
JMP @miv_l
miv_y:
MOVI r1,1
JMP @miv_d
miv_n:
MOVI r1,0
miv_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_emit_va: append the variadic arguments joined by ", "
mp_emit_va:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MPENT
LDB r1,r1,1
SHL r1,r1,25
SHR r1,r1,25
ST r1,r0,#W_MPVA
LD r2,r0,#W_MPARGN
CMP r1,r2
JMP[GE] @mev_d
mev_l:
LD r1,r0,#W_MPVA
LD r2,r0,#W_MPARGN
CMP r1,r2
JMP[GE] @mev_d
CALL @mp_emit_arg
LD r1,r0,#W_MPVA
ADD r1,r1,r13
ST r1,r0,#W_MPVA
LD r2,r0,#W_MPARGN
CMP r1,r2
JMP[GE] @mev_d
MOVI r1,44
CALL @mp_sub_putc
MOVI r1,32
CALL @mp_sub_putc
JMP @mev_l
mev_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mp_emit_va_str: append the variadic arguments, escaped, joined by ", "
mp_emit_va_str:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MPENT
LDB r1,r1,1
SHL r1,r1,25
SHR r1,r1,25
ST r1,r0,#W_MPVA
mevs_l:
LD r1,r0,#W_MPVA
LD r2,r0,#W_MPARGN
CMP r1,r2
JMP[GE] @mevs_d
CALL @mp_arg_get
ST r1,r0,#W_MPK
ST r2,r0,#W_MPN
mevs_c:
LD r2,r0,#W_MPN
CMP r2,r0
JMP[EQ] @mevs_next
LD r1,r0,#W_MPK
LDB r1,r1,0
ST r1,r0,#W_MPCHAR
MOVI r3,34
CMP r1,r3
JMP[EQ] @mevs_esc
MOVI r3,92
CMP r1,r3
JMP[NE] @mevs_put
mevs_esc:
MOVI r1,92
CALL @mp_sub_putc
mevs_put:
LD r1,r0,#W_MPCHAR
CALL @mp_sub_putc
LD r1,r0,#W_MPK
ADD r1,r1,r13
ST r1,r0,#W_MPK
LD r2,r0,#W_MPN
SUB r2,r2,r13
ST r2,r0,#W_MPN
JMP @mevs_c
mevs_next:
LD r1,r0,#W_MPVA
ADD r1,r1,r13
ST r1,r0,#W_MPVA
LD r2,r0,#W_MPARGN
CMP r1,r2
JMP[GE] @mevs_d
MOVI r1,44
CALL @mp_sub_putc
MOVI r1,32
CALL @mp_sub_putc
JMP @mevs_l
mevs_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mpe_sub: substitute the function body into the current substitution buffer
mpe_sub:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MPENT
CALL @mp_get_bodylen
ST r1,r0,#W_MPBLEN
ST r0,r0,#W_MPI
ST r0,r0,#W_MPOUTL
mpe_b_l:
LD r1,r0,#W_MPI
LD r2,r0,#W_MPBLEN
CMP r1,r2
JMP[GE] @mpe_b_done
LD r3,r0,#W_MPENT
ADD r3,r3,r1
ADDI r3,r3,#MPBODY
LDB r3,r3,0
ST r3,r0,#W_MPCHAR
; raw string literal in replacement body: copy atomically (no param subst)
LD r1,r0,#W_MPENT
LD r2,r0,#W_MPI
ADD r1,r1,r2
ADDI r1,r1,#MPBODY
LD r2,r0,#W_MPENT
LD r3,r0,#W_MPBLEN
ADD r2,r2,r3
ADDI r2,r2,#MPBODY
CALL @mp_raw_end
CMP r1,r0
JMP[EQ] @mpe_b_notraw
ST r1,r0,#W_RAWEND
mpe_b_raw_l:
LD r1,r0,#W_MPENT
LD r2,r0,#W_MPI
ADD r1,r1,r2
ADDI r1,r1,#MPBODY
LD r2,r0,#W_RAWEND
CMP r1,r2
JMP[GE] @mpe_b_l
LDB r1,r1,0
CALL @mp_sub_putc
LD r1,r0,#W_MPI
ADD r1,r1,r13
ST r1,r0,#W_MPI
JMP @mpe_b_raw_l
mpe_b_notraw:
LD r3,r0,#W_MPCHAR
MOVI r4,34
CMP r3,r4
JMP[EQ] @mpe_b_lit
MOVI r4,39
CMP r3,r4
JMP[EQ] @mpe_b_lit
MOVI r4,35
CMP r3,r4
JMP[EQ] @mpe_b_hash
LD r3,r0,#W_MPCHAR
MOVI r4,92
CMP r3,r4
JMP[NE] @mpe_b_chkid
LD r1,r0,#W_MPENT
LD r2,r0,#W_MPI
ADD r1,r1,r2
ADDI r1,r1,#MPBODY
LD r2,r0,#W_MPENT
LD r3,r0,#W_MPBLEN
ADD r2,r2,r3
ADDI r2,r2,#MPBODY
LA r3,#MPTMP
CALL @mp_take_ident
CMP r2,r0
JMP[EQ] @mpe_b_char
JMP @mpe_bi_scanned
mpe_b_chkid:
LD r1,r0,#W_MPCHAR
CALL @mp_id0
CMP r1,r0
JMP[EQ] @mpe_b_char
JMP @mpe_b_ident
mpe_b_char:
LD r1,r0,#W_MPCHAR
CALL @mp_sub_putc
LD r1,r0,#W_MPI
ADD r1,r1,r13
ST r1,r0,#W_MPI
JMP @mpe_b_l
mpe_b_lit:
LD r1,r0,#W_MPCHAR
ST r1,r0,#W_MPQ
CALL @mp_sub_putc
LD r1,r0,#W_MPI
ADD r1,r1,r13
ST r1,r0,#W_MPI
mpe_bll:
LD r1,r0,#W_MPI
LD r2,r0,#W_MPBLEN
CMP r1,r2
JMP[GE] @mpe_b_done
LD r3,r0,#W_MPENT
ADD r3,r3,r1
ADDI r3,r3,#MPBODY
LDB r3,r3,0
ST r3,r0,#W_MPCHAR
LD r1,r0,#W_MPCHAR
CALL @mp_sub_putc
LD r1,r0,#W_MPI
ADD r1,r1,r13
ST r1,r0,#W_MPI
LD r1,r0,#W_MPCHAR
MOVI r2,92
CMP r1,r2
JMP[NE] @mpe_blq
; escaped char
LD r1,r0,#W_MPI
LD r2,r0,#W_MPBLEN
CMP r1,r2
JMP[GE] @mpe_b_done
LD r3,r0,#W_MPENT
ADD r3,r3,r1
ADDI r3,r3,#MPBODY
LDB r1,r3,0
CALL @mp_sub_putc
LD r1,r0,#W_MPI
ADD r1,r1,r13
ST r1,r0,#W_MPI
JMP @mpe_bll
mpe_blq:
LD r2,r0,#W_MPQ
CMP r1,r2
JMP[NE] @mpe_bll
JMP @mpe_b_l
mpe_b_hash:
; '##' paste
LD r1,r0,#W_MPI
ADD r2,r1,r13
LD r3,r0,#W_MPBLEN
CMP r2,r3
JMP[GE] @mpe_hash_one
LD r4,r0,#W_MPENT
ADD r4,r4,r2
ADDI r4,r4,#MPBODY
LDB r4,r4,0
MOVI r5,35
CMP r4,r5
JMP[NE] @mpe_hash_one
CALL @mp_sub_trim
LD r1,r0,#W_MPI
ADDI r1,r1,2
ST r1,r0,#W_MPI
mpe_paste_l:
LD r1,r0,#W_MPI
LD r2,r0,#W_MPBLEN
CMP r1,r2
JMP[GE] @mpe_b_l
LD r3,r0,#W_MPENT
ADD r3,r3,r1
ADDI r3,r3,#MPBODY
LDB r3,r3,0
MOVI r4,32
CMP r3,r4
JMP[EQ] @mpe_paste_a
MOVI r4,9
CMP r3,r4
JMP[NE] @mpe_paste_chk
mpe_paste_a:
ADD r1,r1,r13
ST r1,r0,#W_MPI
JMP @mpe_paste_l
mpe_paste_chk:
; GNU ", ##__VA_ARGS__": drop the comma when the variadic list is empty
LD r1,r0,#W_MPENT
LDB r1,r1,1
SHR r1,r1,7
CMP r1,r0
JMP[EQ] @mpe_b_l
LD r1,r0,#W_MPENT
LD r2,r0,#W_MPI
ADD r1,r1,r2
ADDI r1,r1,#MPBODY
MOVI r2,11
CALL @mp_is_va
CMP r1,r0
JMP[EQ] @mpe_b_l
LD r1,r0,#W_MPENT
LDB r1,r1,1
SHL r1,r1,25
SHR r1,r1,25
LD r2,r0,#W_MPARGN
CMP r2,r1
JMP[GT] @mpe_b_l
CALL @mp_sub_trim
LD r2,r0,#W_MPOUTL
CMP r2,r0
JMP[EQ] @mpe_paste_sv
ADDI r3,r2,-1
LD r4,r0,#W_MPMPSUB
ADD r4,r4,r3
LDB r4,r4,0
MOVI r5,44
CMP r4,r5
JMP[NE] @mpe_paste_sv
SUB r2,r2,r13
ST r2,r0,#W_MPOUTL
CALL @mp_sub_trim
mpe_paste_sv:
LD r1,r0,#W_MPI
ADDI r1,r1,11
ST r1,r0,#W_MPI
JMP @mpe_b_l
mpe_hash_one:
; possible stringification
LD r1,r0,#W_MPI
ADD r1,r1,r13
ST r1,r0,#W_MPSTART
ST r1,r0,#W_MPI
mpe_hs_sp:
LD r1,r0,#W_MPI
LD r2,r0,#W_MPBLEN
CMP r1,r2
JMP[GE] @mpe_hash_copy
LD r3,r0,#W_MPENT
ADD r3,r3,r1
ADDI r3,r3,#MPBODY
LDB r3,r3,0
MOVI r4,32
CMP r3,r4
JMP[EQ] @mpe_hs_a
MOVI r4,9
CMP r3,r4
JMP[NE] @mpe_hs_name
mpe_hs_a:
ADD r1,r1,r13
ST r1,r0,#W_MPI
JMP @mpe_hs_sp
mpe_hs_name:
LD r1,r0,#W_MPENT
LD r2,r0,#W_MPI
ADD r1,r1,r2
ADDI r1,r1,#MPBODY
LD r2,r0,#W_MPENT
LD r3,r0,#W_MPBLEN
ADD r2,r2,r3
ADDI r2,r2,#MPBODY
LA r3,#MPTMP
CALL @mp_take_ident
LD r3,r0,#W_MPENT
ADDI r3,r3,#MPBODY
SUB r1,r1,r3
ST r1,r0,#W_MPJ
LA r3,#MPTMP
ST r3,r0,#W_MPK
ST r2,r0,#W_MPN
mpe_hs_end:
LD r1,r0,#W_MPK
LD r2,r0,#W_MPN
CALL @mp_param_find
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[NE] @mpe_hs_param
LD r1,r0,#W_MPK
LD r2,r0,#W_MPN
CALL @mp_is_va
CMP r1,r0
JMP[EQ] @mpe_hash_copy
MOVI r1,34
CALL @mp_sub_putc
CALL @mp_emit_va_str
MOVI r1,34
CALL @mp_sub_putc
LD r1,r0,#W_MPJ
ST r1,r0,#W_MPI
JMP @mpe_b_l
mpe_hs_param:
ST r1,r0,#W_MPK
MOVI r1,34
CALL @mp_sub_putc
LD r1,r0,#W_MPK
CALL @mp_arg_get
ST r1,r0,#W_MPK
ST r2,r0,#W_MPN
mpe_hs_c:
LD r2,r0,#W_MPN
CMP r2,r0
JMP[EQ] @mpe_hs_q
LD r1,r0,#W_MPK
LDB r1,r1,0
ST r1,r0,#W_MPCHAR
MOVI r3,34
CMP r1,r3
JMP[EQ] @mpe_hs_esc
MOVI r3,92
CMP r1,r3
JMP[NE] @mpe_hs_put
mpe_hs_esc:
MOVI r1,92
CALL @mp_sub_putc
mpe_hs_put:
LD r1,r0,#W_MPCHAR
CALL @mp_sub_putc
LD r1,r0,#W_MPK
ADD r1,r1,r13
ST r1,r0,#W_MPK
LD r2,r0,#W_MPN
SUB r2,r2,r13
ST r2,r0,#W_MPN
JMP @mpe_hs_c
mpe_hs_q:
MOVI r1,34
CALL @mp_sub_putc
LD r1,r0,#W_MPJ
ST r1,r0,#W_MPI
JMP @mpe_b_l
mpe_hash_copy:
LD r1,r0,#W_MPSTART
ST r1,r0,#W_MPI
MOVI r1,35
CALL @mp_sub_putc
JMP @mpe_b_l
mpe_b_ident:
LD r1,r0,#W_MPENT
LD r2,r0,#W_MPI
ADD r1,r1,r2
ADDI r1,r1,#MPBODY
LD r2,r0,#W_MPENT
LD r3,r0,#W_MPBLEN
ADD r2,r2,r3
ADDI r2,r2,#MPBODY
LA r3,#MPTMP
CALL @mp_take_ident
mpe_bi_scanned:
LD r3,r0,#W_MPENT
ADDI r3,r3,#MPBODY
SUB r3,r1,r3
ST r3,r0,#W_MPJ
LA r3,#MPTMP
ST r3,r0,#W_MPK
ST r2,r0,#W_MPN
LD r1,r0,#W_MPK
LD r2,r0,#W_MPN
CALL @mp_is_va
CMP r1,r0
JMP[NE] @mpe_bi_va
LD r1,r0,#W_MPK
LD r2,r0,#W_MPN
CALL @mp_param_find
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[NE] @mpe_bi_arg
; copy the canonical identifier unchanged
LD r4,r0,#W_MPK
LD r5,r0,#W_MPN
mpe_bi_cp:
CMP r5,r0
JMP[EQ] @mpe_bi_done
LDB r1,r4,0
CALL @mp_sub_putc
ADD r4,r4,r13
SUB r5,r5,r13
JMP @mpe_bi_cp
mpe_bi_done:
LD r1,r0,#W_MPJ
ST r1,r0,#W_MPI
JMP @mpe_b_l
mpe_bi_arg:
CALL @mp_emit_arg
LD r1,r0,#W_MPJ
ST r1,r0,#W_MPI
JMP @mpe_b_l
mpe_bi_va:
CALL @mp_emit_va
LD r1,r0,#W_MPJ
ST r1,r0,#W_MPI
JMP @mpe_b_l
mpe_b_done:
MOVI r1,1
JMP @mpe_d
mpe_fail:
MOVI r1,0
mpe_d:
SUB r14,r14,r13
LD r15,r14,0
RET

mp_s_define:
.str "define"
mp_s_undef:
.str "undef"
mp_s_line:
.str "line"
mp_s_ifdef:
.str "ifdef"
mp_s_ifndef:
.str "ifndef"
mp_s_if:
.str "if"
mp_s_elif:
.str "elif"
mp_s_else:
.str "else"
mp_s_endif:
.str "endif"
mp_s_va:
.str "__VA_ARGS__"
mp_s_defined:
.str "defined"

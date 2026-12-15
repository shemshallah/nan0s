; nmod_attn.nas - multi-token causal attention over f32 Q/K/V.
;
; This is the attention primitive for the layer stack.  It takes caller-owned
; f32 matrices:
;   Q/K/V: n_tokens * dim f32 words, row-major.
;   causal=1 limits token t to keys s<=t; causal=0 attends to all keys.
; Scores are QK^T / sqrt(dim), softmax in f32, then sum_s p_s * V_s.
;
; API:
;   nmod_attn r1=q r2=k r3=v r4=n_tokens r5=dim r6=out r7=causal -> 0/-1
;
; Limits: n_tokens 1..8, dim 1..64.  Scores live at 0x5560 (8x8 words);
; temps at 0x55A0.  This is the exact reference path, not a fused kernel.

.equ NMA 0x5560
.equ NMA_TMP 0x55A0

nmod_attn:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NMA_TMP+0      ; q
  ST r2,r0,#NMA_TMP+1      ; k
  ST r3,r0,#NMA_TMP+2      ; v
  ST r4,r0,#NMA_TMP+3      ; n
  ST r5,r0,#NMA_TMP+4      ; dim
  ST r6,r0,#NMA_TMP+5      ; out
  ST r7,r0,#NMA_TMP+6      ; causal
  CMP r4,r0
  JMP[LE] @nma_bad
  MOVI r2,8
  CMP r4,r2
  JMP[GT] @nma_bad
  CMP r5,r0
  JMP[LE] @nma_bad
  MOVI r2,64
  CMP r5,r2
  JMP[GT] @nma_bad

  ; scale = 1 / sqrt(dim)
  CVTIF r1,r5
  FSQRT r1,r1
  LA r2,0x3F800000
  FDIV r1,r2,r1
  ST r1,r0,#NMA_TMP+7

  ; scores
  ST r0,r0,#NMA_TMP+8      ; t
nma_t:
  LD r1,r0,#NMA_TMP+8
  LD r2,r0,#NMA_TMP+3
  CMP r1,r2
  JMP[GE] @nma_scores_done
  ST r0,r0,#NMA_TMP+9      ; s
nma_s:
  LD r1,r0,#NMA_TMP+9
  LD r2,r0,#NMA_TMP+3
  CMP r1,r2
  JMP[GE] @nma_next_t
  ; causal: skip s > t
  LD r3,r0,#NMA_TMP+6
  CMP r3,r0
  JMP[EQ] @nma_dot
  LD r2,r0,#NMA_TMP+8
  CMP r1,r2
  JMP[GT] @nma_skip_s
nma_dot:
  ; dot = sum_d q[t*dim+d] * k[s*dim+d]
  ST r0,r0,#NMA_TMP+10     ; acc
  ST r0,r0,#NMA_TMP+11     ; d
nma_d:
  LD r1,r0,#NMA_TMP+11
  LD r2,r0,#NMA_TMP+4
  CMP r1,r2
  JMP[GE] @nma_dot_done
  ; q index = t*dim + d
  LD r2,r0,#NMA_TMP+8
  LD r3,r0,#NMA_TMP+4
  MUL r2,r2,r3
  ADD r2,r2,r1
  LD r3,r0,#NMA_TMP+0
  ADD r3,r3,r2
  LD r4,r3,0
  ; k index = s*dim + d
  LD r2,r0,#NMA_TMP+9
  LD r3,r0,#NMA_TMP+4
  MUL r2,r2,r3
  ADD r2,r2,r1
  LD r3,r0,#NMA_TMP+1
  ADD r3,r3,r2
  LD r5,r3,0
  FMUL r4,r4,r5
  LD r5,r0,#NMA_TMP+10
  FADD r5,r5,r4
  ST r5,r0,#NMA_TMP+10
  LD r1,r0,#NMA_TMP+11
  ADD r1,r1,r13
  ST r1,r0,#NMA_TMP+11
  JMP @nma_d
nma_dot_done:
  LD r1,r0,#NMA_TMP+10
  LD r2,r0,#NMA_TMP+7
  FMUL r1,r1,r2
  ; score[t*8+s] = dot
  LD r2,r0,#NMA_TMP+8
  SHL r2,r2,3
  LD r3,r0,#NMA_TMP+9
  ADD r2,r2,r3
  ADD r2,r2,r0
  LA r3,#NMA
  ADD r2,r3,r2
  ST r1,r2,0
nma_skip_s:
  LD r1,r0,#NMA_TMP+9
  ADD r1,r1,r13
  ST r1,r0,#NMA_TMP+9
  JMP @nma_s
nma_next_t:
  LD r1,r0,#NMA_TMP+8
  ADD r1,r1,r13
  ST r1,r0,#NMA_TMP+8
  JMP @nma_t
nma_scores_done:

  ; softmax + output per token
  ST r0,r0,#NMA_TMP+8
nma_ot:
  LD r1,r0,#NMA_TMP+8
  LD r2,r0,#NMA_TMP+3
  CMP r1,r2
  JMP[GE] @nma_ok
  ; max over s<=t (causal) or all s
  LD r2,r0,#NMA_TMP+0
  ; initialize max = score[t*8+0]
  LD r3,r0,#NMA_TMP+8
  SHL r3,r3,3
  LA r4,#NMA
  ADD r4,r4,r3
  LD r5,r4,0
  ST r5,r0,#NMA_TMP+12
  ST r0,r0,#NMA_TMP+9
nma_max:
  LD r1,r0,#NMA_TMP+9
  LD r2,r0,#NMA_TMP+3
  CMP r1,r2
  JMP[GE] @nma_max_done
  LD r3,r0,#NMA_TMP+6
  CMP r3,r0
  JMP[EQ] @nma_max_use
  LD r2,r0,#NMA_TMP+8
  CMP r1,r2
  JMP[GT] @nma_max_next
nma_max_use:
  LD r3,r0,#NMA_TMP+8
  SHL r3,r3,3
  ADD r3,r3,r1
  LA r4,#NMA
  ADD r4,r4,r3
  LD r5,r4,0
  LD r6,r0,#NMA_TMP+12
  FCMP r5,r6
  JMP[LE] @nma_max_next
  ST r5,r0,#NMA_TMP+12
nma_max_next:
  LD r1,r0,#NMA_TMP+9
  ADD r1,r1,r13
  ST r1,r0,#NMA_TMP+9
  JMP @nma_max
nma_max_done:
  ; exp(score-max) and sum
  ST r0,r0,#NMA_TMP+9
  ST r0,r0,#NMA_TMP+13     ; sum
nma_exp:
  LD r1,r0,#NMA_TMP+9
  LD r2,r0,#NMA_TMP+3
  CMP r1,r2
  JMP[GE] @nma_exp_done
  LD r3,r0,#NMA_TMP+6
  CMP r3,r0
  JMP[EQ] @nma_exp_use
  LD r2,r0,#NMA_TMP+8
  CMP r1,r2
  JMP[GT] @nma_exp_next
nma_exp_use:
  LD r3,r0,#NMA_TMP+8
  SHL r3,r3,3
  ADD r3,r3,r1
  LA r4,#NMA
  ADD r4,r4,r3
  LD r5,r4,0
  LD r6,r0,#NMA_TMP+12
  FSUB r5,r5,r6
  FEXP r5,r5
  ST r5,r4,0
  LD r6,r0,#NMA_TMP+13
  FADD r6,r6,r5
  ST r6,r0,#NMA_TMP+13
nma_exp_next:
  LD r1,r0,#NMA_TMP+9
  ADD r1,r1,r13
  ST r1,r0,#NMA_TMP+9
  JMP @nma_exp
nma_exp_done:
  ; out[t*dim+d] = sum_s exp_s/sum * V[s*dim+d]
  ST r0,r0,#NMA_TMP+11     ; d
nma_od:
  LD r1,r0,#NMA_TMP+11
  LD r2,r0,#NMA_TMP+4
  CMP r1,r2
  JMP[GE] @nma_ot_next
  ST r0,r0,#NMA_TMP+14     ; acc
  ST r0,r0,#NMA_TMP+9      ; s
nma_os:
  LD r1,r0,#NMA_TMP+9
  LD r2,r0,#NMA_TMP+3
  CMP r1,r2
  JMP[GE] @nma_os_done
  LD r3,r0,#NMA_TMP+6
  CMP r3,r0
  JMP[EQ] @nma_os_use
  LD r2,r0,#NMA_TMP+8
  CMP r1,r2
  JMP[GT] @nma_os_next
nma_os_use:
  LD r3,r0,#NMA_TMP+8
  SHL r3,r3,3
  ADD r3,r3,r1
  LA r4,#NMA
  ADD r4,r4,r3
  LD r5,r4,0
  LD r6,r0,#NMA_TMP+13
  FDIV r5,r5,r6
  ; V[s*dim+d]
  LD r2,r0,#NMA_TMP+9
  LD r3,r0,#NMA_TMP+4
  MUL r2,r2,r3
  LD r3,r0,#NMA_TMP+11
  ADD r2,r2,r3
  LD r3,r0,#NMA_TMP+2
  ADD r3,r3,r2
  LD r6,r3,0
  FMUL r5,r5,r6
  LD r6,r0,#NMA_TMP+14
  FADD r6,r6,r5
  ST r6,r0,#NMA_TMP+14
nma_os_next:
  LD r1,r0,#NMA_TMP+9
  ADD r1,r1,r13
  ST r1,r0,#NMA_TMP+9
  JMP @nma_os
nma_os_done:
  LD r1,r0,#NMA_TMP+8
  LD r2,r0,#NMA_TMP+4
  MUL r1,r1,r2
  LD r2,r0,#NMA_TMP+11
  ADD r1,r1,r2
  LD r2,r0,#NMA_TMP+5
  ADD r2,r2,r1
  LD r3,r0,#NMA_TMP+14
  ST r3,r2,0
  LD r1,r0,#NMA_TMP+11
  ADD r1,r1,r13
  ST r1,r0,#NMA_TMP+11
  JMP @nma_od
nma_ot_next:
  LD r1,r0,#NMA_TMP+8
  ADD r1,r1,r13
  ST r1,r0,#NMA_TMP+8
  JMP @nma_ot
nma_ok:
  MOVI r1,0
  JMP @nma_out
nma_bad:
  LA r1,0xFFFFFFFF
nma_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; Single-query attention over a cached K/V span.
;   nmod_attn_1 r1=q r2=kbase r3=vbase r4=n_keys r5=dim r6=out -> 0/-1
; K/V are row-major (s*dim+d); output is out[d].  Scores live at
; N1_SCORES (512 words), core scratch at N1.  This is the incremental-decode
; path; it is used one query head at a time.
.equ N1 0x5680
.equ N1_SCORES 0x03E39100

; nmod_attn_1: single-query attention over cached K/V.  The native fused
; branch is selected when nq_ktab_init has published the kernels.  Portable
; builds place the kernel scratch above the C-VM arena; a64_smol_env.sh
; keeps the original A64 scratch address.
;   r1=q r2=kbase r3=vbase r4=n_keys r5=dim r6=out -> 0
nmod_attn_1:
  ST r15,r14,0
  ADD r14,r14,r13
  LA r7,#SMOL_NATIVE
  LD r7,r7,0
  CMP r7,r0
  JMP[EQ] @nmod_attn_1_scalar
  LA r9,#SMOL_KTAB
  LD r8,r9,13
  CODELEN r8
  LD r7,r9,12
  EXECN r7
  MOVI r1,0
nmod_attn_1_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

nmod_attn_1_scalar:
  ST r1,r0,#N1+0
  ST r2,r0,#N1+1
  ST r3,r0,#N1+2
  ST r4,r0,#N1+3
  ST r5,r0,#N1+4
  ST r6,r0,#N1+5
  CMP r4,r0
  JMP[LE] @n1_bad
  MOVI r2,512
  CMP r4,r2
  JMP[GT] @n1_bad
  CMP r5,r0
  JMP[LE] @n1_bad
  MOVI r2,64
  CMP r5,r2
  JMP[GT] @n1_bad
  CVTIF r1,r5
  FSQRT r1,r1
  LA r2,0x3F800000
  FDIV r1,r2,r1
  ST r1,r0,#N1+6
  LA r1,0xFF800000
  ST r1,r0,#N1+7
  ST r0,r0,#N1+8
n1_s:
  LD r1,r0,#N1+8
  LD r2,r0,#N1+3
  CMP r1,r2
  JMP[GE] @n1_sd
  ST r0,r0,#N1+9
  ST r0,r0,#N1+10
n1_d:
  LD r1,r0,#N1+9
  LD r2,r0,#N1+4
  CMP r1,r2
  JMP[GE] @n1_dd
  LD r2,r0,#N1+0
  ADD r2,r2,r1
  LD r3,r2,0
  LD r4,r0,#N1+8
  LD r5,r0,#N1+4
  MUL r4,r4,r5
  ADD r4,r4,r1
  LD r5,r0,#N1+1
  ADD r5,r5,r4
  LD r6,r5,0
  FMUL r3,r3,r6
  LD r6,r0,#N1+10
  FADD r6,r6,r3
  ST r6,r0,#N1+10
  LD r1,r0,#N1+9
  ADD r1,r1,r13
  ST r1,r0,#N1+9
  JMP @n1_d
n1_dd:
  LD r1,r0,#N1+10
  LD r2,r0,#N1+6
  FMUL r1,r1,r2
  LD r2,r0,#N1+8
  LA r3,#N1_SCORES
  ADD r3,r3,r2
  ST r1,r3,0
  LD r2,r0,#N1+7
  FCMP r1,r2
  JMP[LE] @n1_sn
  ST r1,r0,#N1+7
n1_sn:
  LD r1,r0,#N1+8
  ADD r1,r1,r13
  ST r1,r0,#N1+8
  JMP @n1_s
n1_sd:
  ST r0,r0,#N1+11
  ST r0,r0,#N1+8
n1_e:
  LD r1,r0,#N1+8
  LD r2,r0,#N1+3
  CMP r1,r2
  JMP[GE] @n1_ed
  LA r3,#N1_SCORES
  ADD r3,r3,r1
  LD r4,r3,0
  LD r5,r0,#N1+7
  FSUB r4,r4,r5
  FEXP r4,r4
  ST r4,r3,0
  LD r5,r0,#N1+11
  FADD r5,r5,r4
  ST r5,r0,#N1+11
  LD r1,r0,#N1+8
  ADD r1,r1,r13
  ST r1,r0,#N1+8
  JMP @n1_e
n1_ed:
  ST r0,r0,#N1+12
n1_od:
  LD r1,r0,#N1+12
  LD r2,r0,#N1+4
  CMP r1,r2
  JMP[GE] @n1_ok
  ST r0,r0,#N1+13
  ST r0,r0,#N1+8
n1_os:
  LD r1,r0,#N1+8
  LD r2,r0,#N1+3
  CMP r1,r2
  JMP[GE] @n1_osd
  LA r3,#N1_SCORES
  ADD r3,r3,r1
  LD r4,r3,0
  LD r5,r0,#N1+11
  FDIV r4,r4,r5
  LD r5,r0,#N1+8
  LD r6,r0,#N1+4
  MUL r5,r5,r6
  LD r6,r0,#N1+12
  ADD r5,r5,r6
  LD r6,r0,#N1+2
  ADD r6,r6,r5
  LD r6,r6,0
  FMUL r4,r4,r6
  LD r5,r0,#N1+13
  FADD r5,r5,r4
  ST r5,r0,#N1+13
  LD r1,r0,#N1+8
  ADD r1,r1,r13
  ST r1,r0,#N1+8
  JMP @n1_os
n1_osd:
  LD r2,r0,#N1+5
  LD r3,r0,#N1+12
  ADD r2,r2,r3
  LD r4,r0,#N1+13
  ST r4,r2,0
  LD r1,r0,#N1+12
  ADD r1,r1,r13
  ST r1,r0,#N1+12
  JMP @n1_od
n1_ok:
  MOVI r1,0
  JMP @n1_out
n1_bad:
  LA r1,0xFFFFFFFF
n1_out:
  JMP @nmod_attn_1_out

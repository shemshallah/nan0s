; nmod_gqa2.nas - two-query-head / one-KV-head GQA sublayer.
;
; This is the first grouped-query attention shape: Q1 and Q2 each have their
; own projection, while K and V are projected once and shared.  Each Q head
; runs causal attention against the shared K/V, the two head contexts are
; concatenated per token, and one Wo projection produces the residual.
;
; Context (32 words):
;   +0 magic "GQA2" 0x32415147       +1 n_tokens (1..8)
;   +2 head_dim (32)                  +3 model_dim (2*head_dim)
;   +4 eps bits                       +5 x tokens
;   +6 norm weight                    +7 Wq1
;   +8 Wq2                            +9 Wk
;   +10 Wv                           +11 Wo
;   +12 qk rows (=head_dim)           +13 qk blocks per row
;   +14 wo rows (=model_dim)          +15 wo blocks per row
;   +16 norm buffer                   +17 Q1
;   +18 Q2                            +19 K
;   +20 V                             +21 ctx1
;   +22 ctx2                          +23 concat
;   +24 out                           +25..31 reserved
;
; API: nmod_gqa2 r1=ctx -> 0/-1
; Scratch 0x5600..0x561F.

.include "nmodel.nas"
.include "nmod_attn.nas"

.equ GQ2_MAGIC 0x32415147
.equ GQ2 0x5600

nmod_gqa2:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#GQ2+0
  LD r2,r1,0
  LA r3,#GQ2_MAGIC
  CMP r2,r3
  JMP[NE] @gq2_fail
  LD r2,r1,1
  CMP r2,r0
  JMP[LE] @gq2_fail
  LD r2,r1,2
  CMP r2,r0
  JMP[LE] @gq2_fail
  LD r2,r1,3
  CMP r2,r0
  JMP[LE] @gq2_fail

  ; project Q1/Q2/K/V per token
  ST r0,r0,#GQ2+25
gq2_t:
  LD r1,r0,#GQ2+25
  LD r2,r0,#GQ2+0
  LD r2,r2,1
  CMP r1,r2
  JMP[GE] @gq2_attn
  ; offm = t*model_dim, offh = t*head_dim
  LD r2,r0,#GQ2+0
  LD r2,r2,3
  MUL r3,r1,r2
  ST r3,r0,#GQ2+26
  LD r2,r0,#GQ2+0
  LD r2,r2,2
  MUL r3,r1,r2
  ST r3,r0,#GQ2+27
  ; norm_t
  LD r1,r0,#GQ2+0
  LD r2,r1,16
  LD r3,r0,#GQ2+26
  ADD r2,r2,r3
  ST r2,r0,#GQ2+28
  LD r1,r1,5
  LD r2,r0,#GQ2+26
  ADD r1,r1,r2
  LD r2,r0,#GQ2+0
  LD r2,r2,6
  LD r3,r0,#GQ2+0
  LD r3,r3,3
  LD r4,r0,#GQ2+0
  LD r4,r4,4
  LD r5,r0,#GQ2+28
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @gq2_fail

  ; Q1_t
  LD r1,r0,#GQ2+0
  LD r1,r1,7
  LD r2,r0,#GQ2+0
  LD r2,r2,12
  LD r3,r0,#GQ2+0
  LD r3,r3,13
  LD r4,r0,#GQ2+28
  LD r5,r0,#GQ2+0
  LD r5,r5,17
  LD r6,r0,#GQ2+27
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gq2_fail

  ; Q2_t
  LD r1,r0,#GQ2+0
  LD r1,r1,8
  LD r2,r0,#GQ2+0
  LD r2,r2,12
  LD r3,r0,#GQ2+0
  LD r3,r3,13
  LD r4,r0,#GQ2+28
  LD r5,r0,#GQ2+0
  LD r5,r5,18
  LD r6,r0,#GQ2+27
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gq2_fail

  ; K_t
  LD r1,r0,#GQ2+0
  LD r1,r1,9
  LD r2,r0,#GQ2+0
  LD r2,r2,12
  LD r3,r0,#GQ2+0
  LD r3,r3,13
  LD r4,r0,#GQ2+28
  LD r5,r0,#GQ2+0
  LD r5,r5,19
  LD r6,r0,#GQ2+27
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gq2_fail

  ; V_t
  LD r1,r0,#GQ2+0
  LD r1,r1,10
  LD r2,r0,#GQ2+0
  LD r2,r2,12
  LD r3,r0,#GQ2+0
  LD r3,r3,13
  LD r4,r0,#GQ2+28
  LD r5,r0,#GQ2+0
  LD r5,r5,20
  LD r6,r0,#GQ2+27
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gq2_fail

  LD r1,r0,#GQ2+25
  ADD r1,r1,r13
  ST r1,r0,#GQ2+25
  JMP @gq2_t

gq2_attn:
  ; ctx1 = attn(Q1,K,V), ctx2 = attn(Q2,K,V)
  LD r1,r0,#GQ2+0
  LD r1,r1,17
  LD r2,r0,#GQ2+0
  LD r2,r2,19
  LD r3,r0,#GQ2+0
  LD r3,r3,20
  LD r4,r0,#GQ2+0
  LD r4,r4,1
  LD r5,r0,#GQ2+0
  LD r5,r5,2
  LD r6,r0,#GQ2+0
  LD r6,r6,21
  MOVI r7,1
  CALL @nmod_attn
  CMP r1,r0
  JMP[NE] @gq2_fail
  LD r1,r0,#GQ2+0
  LD r1,r1,18
  LD r2,r0,#GQ2+0
  LD r2,r2,19
  LD r3,r0,#GQ2+0
  LD r3,r3,20
  LD r4,r0,#GQ2+0
  LD r4,r4,1
  LD r5,r0,#GQ2+0
  LD r5,r5,2
  LD r6,r0,#GQ2+0
  LD r6,r6,22
  MOVI r7,1
  CALL @nmod_attn
  CMP r1,r0
  JMP[NE] @gq2_fail

  ; concat + Wo + residual per token
  ST r0,r0,#GQ2+25
gq2_w:
  LD r1,r0,#GQ2+25
  LD r2,r0,#GQ2+0
  LD r2,r2,1
  CMP r1,r2
  JMP[GE] @gq2_ok
  LD r2,r0,#GQ2+0
  LD r2,r2,3
  MUL r3,r1,r2
  ST r3,r0,#GQ2+26       ; offm
  LD r2,r0,#GQ2+0
  LD r2,r2,2
  MUL r3,r1,r2
  ST r3,r0,#GQ2+27       ; offh
  ; concat_t
  LD r1,r0,#GQ2+0
  LD r2,r1,23
  LD r3,r0,#GQ2+26
  ADD r2,r2,r3
  ST r2,r0,#GQ2+28
  ; copy ctx1
  ST r0,r0,#GQ2+29
gq2_c1:
  LD r1,r0,#GQ2+29
  LD r2,r0,#GQ2+0
  LD r2,r2,2
  CMP r1,r2
  JMP[GE] @gq2_c2s
  LD r2,r0,#GQ2+0
  LD r2,r2,21
  LD r3,r0,#GQ2+27
  ADD r2,r2,r3
  ADD r2,r2,r1
  LD r2,r2,0
  LD r3,r0,#GQ2+28
  ADD r3,r3,r1
  ST r2,r3,0
  LD r1,r0,#GQ2+29
  ADD r1,r1,r13
  ST r1,r0,#GQ2+29
  JMP @gq2_c1
gq2_c2s:
  ST r0,r0,#GQ2+29
gq2_c2:
  LD r1,r0,#GQ2+29
  LD r2,r0,#GQ2+0
  LD r2,r2,2
  CMP r1,r2
  JMP[GE] @gq2_wo
  LD r2,r0,#GQ2+0
  LD r2,r2,22
  LD r3,r0,#GQ2+27
  ADD r2,r2,r3
  ADD r2,r2,r1
  LD r2,r2,0
  LD r3,r0,#GQ2+28
  LD r4,r0,#GQ2+0
  LD r4,r4,2
  ADD r3,r3,r4
  ADD r3,r3,r1
  ST r2,r3,0
  LD r1,r0,#GQ2+29
  ADD r1,r1,r13
  ST r1,r0,#GQ2+29
  JMP @gq2_c2
gq2_wo:
  ; out_t = Wo * concat_t
  LD r1,r0,#GQ2+0
  LD r1,r1,11
  LD r2,r0,#GQ2+0
  LD r2,r2,14
  LD r3,r0,#GQ2+0
  LD r3,r3,15
  LD r4,r0,#GQ2+28
  LD r5,r0,#GQ2+0
  LD r5,r5,24
  LD r6,r0,#GQ2+26
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gq2_fail
  ; x_t += out_t
  LD r1,r0,#GQ2+0
  LD r1,r1,5
  LD r2,r0,#GQ2+26
  ADD r1,r1,r2
  LD r2,r0,#GQ2+0
  LD r2,r2,24
  LD r3,r0,#GQ2+26
  ADD r2,r2,r3
  LD r3,r0,#GQ2+0
  LD r3,r3,3
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @gq2_fail
  LD r1,r0,#GQ2+25
  ADD r1,r1,r13
  ST r1,r0,#GQ2+25
  JMP @gq2_w

gq2_ok:
  MOVI r1,0
  JMP @gq2_out
gq2_fail:
  LA r1,0xFFFFFFFF
gq2_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

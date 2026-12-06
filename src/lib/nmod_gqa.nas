; nmod_gqa.nas - multi-token grouped-query attention (n_q queries / n_kv KVs).
;
; Each query head has its own Wq; K/V are projected once per KV head and
; shared by n_q/n_kv query heads.  Head contexts are head-major; for n>1 they
; are transposed into a token-major concat before Wo and the residual.
;
; Context (32 words):
;   +0 magic "GQAN" 0x4E415147       +1 n_tokens (1..8)
;   +2 n_q                            +3 n_kv
;   +4 head_dim                       +5 model_dim (=n_q*head_dim)
;   +6 eps bits                       +7 x
;   +8 norm weight                    +9 Wq pointer array (n_q)
;   +10 Wk pointer array (n_kv)       +11 Wv pointer array (n_kv)
;   +12 Wo blocks                     +13 q rows (=head_dim)
;   +14 q blocks per row              +15 wo rows (=model_dim)
;   +16 wo blocks per row             +17 norm buffer (n*model)
;   +18 Q buffer (n_q*n*head_dim)     +19 K buffer (n_kv*n*head_dim)
;   +20 V buffer                      +21 ctx buffer (n_q*n*head_dim)
;   +22 concat buffer (n*model)       +23 out buffer (n*model)
;   +24..31 reserved
;
; API: nmod_gqa r1=ctx -> 0/-1
; Scratch 0x5620..0x564F.

.include "nmodel.nas"
.include "nmod_attn.nas"
.include "nmod_rope.nas"

.equ GQN_MAGIC 0x4E415147
.equ GQN 0x5620

nmod_gqa:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#GQN+0
  LD r2,r1,0
  LA r3,#GQN_MAGIC
  CMP r2,r3
  JMP[NE] @gqn_fail
  LD r2,r1,1
  CMP r2,r0
  JMP[LE] @gqn_fail
  MOVI r3,8
  CMP r2,r3
  JMP[GT] @gqn_fail
  LD r2,r1,2
  CMP r2,r0
  JMP[LE] @gqn_fail
  LD r2,r1,3
  CMP r2,r0
  JMP[LE] @gqn_fail
  LD r2,r1,2
  LD r3,r1,3
  DIVU r4,r2,r3
  MUL r5,r4,r3
  CMP r5,r2
  JMP[NE] @gqn_fail
  ST r4,r0,#GQN+24
  LD r2,r1,2
  LD r3,r1,4
  MUL r4,r2,r3
  LD r5,r1,5
  CMP r4,r5
  JMP[NE] @gqn_fail

  ; project Q/K/V per token
  ST r0,r0,#GQN+25
gqn_t:
  LD r1,r0,#GQN+25
  LD r2,r0,#GQN+0
  LD r2,r2,1
  CMP r1,r2
  JMP[GE] @gqn_attn
  LD r2,r0,#GQN+0
  LD r2,r2,5
  MUL r3,r1,r2
  ST r3,r0,#GQN+26       ; offm
  LD r2,r0,#GQN+0
  LD r2,r2,4
  MUL r3,r1,r2
  ST r3,r0,#GQN+27       ; offh
  LD r1,r0,#GQN+0
  LD r2,r1,17
  LD r3,r0,#GQN+26
  ADD r2,r2,r3
  ST r2,r0,#GQN+28       ; norm_t
  LD r1,r1,7
  LD r2,r0,#GQN+26
  ADD r1,r1,r2
  LD r2,r0,#GQN+0
  LD r2,r2,8
  LD r3,r0,#GQN+0
  LD r3,r3,5
  LD r4,r0,#GQN+0
  LD r4,r4,6
  LD r5,r0,#GQN+28
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @gqn_fail

  ; Q heads
  ST r0,r0,#GQN+29
gqn_q:
  LD r1,r0,#GQN+29
  LD r2,r0,#GQN+0
  LD r2,r2,2
  CMP r1,r2
  JMP[GE] @gqn_kv
  LD r2,r0,#GQN+0
  LD r2,r2,9
  ADD r2,r2,r1
  LD r2,r2,0
  ST r2,r0,#GQN+30
  ; out = Qbuf + (h*n + t)*head_dim
  LD r2,r0,#GQN+0
  LD r2,r2,1
  MUL r3,r1,r2
  LD r4,r0,#GQN+25
  ADD r3,r3,r4
  LD r4,r0,#GQN+0
  LD r4,r4,4
  MUL r3,r3,r4
  LD r4,r0,#GQN+0
  LD r4,r4,18
  ADD r4,r4,r3
  ST r4,r0,#GQN+31
  LD r1,r0,#GQN+30
  LD r2,r0,#GQN+0
  LD r2,r2,13
  LD r3,r0,#GQN+0
  LD r3,r3,14
  LD r4,r0,#GQN+28
  LD r5,r0,#GQN+31
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gqn_fail
  LD r1,r0,#GQN+29
  ADD r1,r1,r13
  ST r1,r0,#GQN+29
  JMP @gqn_q

gqn_kv:
  ST r0,r0,#GQN+29
gqn_k:
  LD r1,r0,#GQN+29
  LD r2,r0,#GQN+0
  LD r2,r2,3
  CMP r1,r2
  JMP[GE] @gqn_next_t
  ; out index = (k*n + t)*head_dim
  LD r2,r0,#GQN+0
  LD r2,r2,1
  MUL r3,r1,r2
  LD r4,r0,#GQN+25
  ADD r3,r3,r4
  LD r4,r0,#GQN+0
  LD r4,r4,4
  MUL r3,r3,r4
  ST r3,r0,#GQN+31
  ; Wk
  LD r2,r0,#GQN+0
  LD r2,r2,10
  ADD r2,r2,r1
  LD r2,r2,0
  ST r2,r0,#GQN+30
  LD r1,r0,#GQN+30
  LD r2,r0,#GQN+0
  LD r2,r2,13
  LD r3,r0,#GQN+0
  LD r3,r3,14
  LD r4,r0,#GQN+28
  LD r5,r0,#GQN+0
  LD r5,r5,19
  LD r6,r0,#GQN+31
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gqn_fail
  ; Wv
  LD r1,r0,#GQN+29
  LD r2,r0,#GQN+0
  LD r2,r2,11
  ADD r2,r2,r1
  LD r2,r2,0
  ST r2,r0,#GQN+30
  LD r1,r0,#GQN+30
  LD r2,r0,#GQN+0
  LD r2,r2,13
  LD r3,r0,#GQN+0
  LD r3,r3,14
  LD r4,r0,#GQN+28
  LD r5,r0,#GQN+0
  LD r5,r5,20
  LD r6,r0,#GQN+31
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gqn_fail
  LD r1,r0,#GQN+29
  ADD r1,r1,r13
  ST r1,r0,#GQN+29
  JMP @gqn_k

gqn_next_t:
  LD r1,r0,#GQN+25
  ADD r1,r1,r13
  ST r1,r0,#GQN+25
  JMP @gqn_t

gqn_attn:
  ; RoPE on head-major Q/K if the context has a table
  LD r2,r0,#GQN+0
  LD r1,r2,39
  CMP r1,r0
  JMP[EQ] @gqn_attn_go
  ; Q
  LD r1,r2,18
  LD r3,r2,2
  LD r4,r2,4
  LD r5,r2,40
  LD r6,r2,39
  LD r2,r2,1
  CALL @nmod_rope
  ; K
  LD r2,r0,#GQN+0
  LD r1,r2,19
  LD r3,r2,3
  LD r4,r2,4
  LD r5,r2,40
  LD r6,r2,39
  LD r2,r2,1
  CALL @nmod_rope
gqn_attn_go:
  ST r0,r0,#GQN+29
gqn_h:
  LD r1,r0,#GQN+29
  LD r2,r0,#GQN+0
  LD r2,r2,2
  CMP r1,r2
  JMP[GE] @gqn_concat
  LD r2,r0,#GQN+24
  DIVU r3,r1,r2
  ST r3,r0,#GQN+30       ; kv
  ; qbase = Qbuf + h*n*head_dim
  LD r2,r0,#GQN+0
  LD r2,r2,1
  MUL r3,r1,r2
  LD r4,r0,#GQN+0
  LD r4,r4,4
  MUL r3,r3,r4
  LD r4,r0,#GQN+0
  LD r4,r4,18
  ADD r4,r4,r3
  ST r4,r0,#GQN+31
  ; shared kv offset = kv*n*head_dim
  LD r3,r0,#GQN+30
  LD r4,r0,#GQN+0
  LD r4,r4,1
  MUL r3,r3,r4
  LD r4,r0,#GQN+0
  LD r4,r4,4
  MUL r3,r3,r4
  ST r3,r0,#GQN+32
  LD r4,r0,#GQN+0
  LD r4,r4,19
  ADD r4,r4,r3
  ST r4,r0,#GQN+33       ; kbase
  LD r4,r0,#GQN+0
  LD r4,r4,20
  ADD r4,r4,r3
  ST r4,r0,#GQN+34       ; vbase
  ; ctxbase = ctxbuf + h*n*head_dim
  LD r3,r0,#GQN+0
  LD r3,r3,1
  MUL r5,r1,r3
  LD r3,r0,#GQN+0
  LD r3,r3,4
  MUL r5,r5,r3
  LD r3,r0,#GQN+0
  LD r3,r3,21
  ADD r3,r3,r5
  ST r3,r0,#GQN+35
  LD r1,r0,#GQN+31
  LD r2,r0,#GQN+33
  LD r3,r0,#GQN+34
  LD r4,r0,#GQN+0
  LD r4,r4,1
  LD r5,r0,#GQN+0
  LD r5,r5,4
  LD r6,r0,#GQN+35
  MOVI r7,1
  CALL @nmod_attn
  CMP r1,r0
  JMP[NE] @gqn_fail
  LD r1,r0,#GQN+29
  ADD r1,r1,r13
  ST r1,r0,#GQN+29
  JMP @gqn_h

gqn_concat:
  ; single token: ctxbuf is already token-major
  ST r0,r0,#GQN+36
  LD r1,r0,#GQN+0
  LD r2,r1,1
  MOVI r3,1
  CMP r2,r3
  JMP[NE] @gqn_transpose
  LD r2,r1,21
  ST r2,r0,#GQN+36       ; concat source = ctxbuf
  JMP @gqn_wo

gqn_transpose:
  ST r0,r0,#GQN+25
gqn_tt:
  LD r1,r0,#GQN+25
  LD r2,r0,#GQN+0
  LD r2,r2,1
  CMP r1,r2
  JMP[GE] @gqn_wo
  ST r0,r0,#GQN+29
gqn_th:
  LD r1,r0,#GQN+29
  LD r2,r0,#GQN+0
  LD r2,r2,2
  CMP r1,r2
  JMP[GE] @gqn_tnext
  ST r0,r0,#GQN+30
gqn_td:
  LD r1,r0,#GQN+30
  LD r2,r0,#GQN+0
  LD r2,r2,4
  CMP r1,r2
  JMP[GE] @gqn_hnext
  ; src = ctxbuf + (h*n+t)*hd + d
  LD r2,r0,#GQN+0
  LD r2,r2,1
  LD r3,r0,#GQN+29
  MUL r4,r3,r2
  LD r5,r0,#GQN+25
  ADD r4,r4,r5
  LD r5,r0,#GQN+0
  LD r5,r5,4
  MUL r4,r4,r5
  ADD r4,r4,r1
  LD r5,r0,#GQN+0
  LD r5,r5,21
  ADD r5,r5,r4
  LD r5,r5,0
  ; dst = concat + t*model + h*hd + d
  LD r2,r0,#GQN+0
  LD r2,r2,5
  LD r3,r0,#GQN+25
  MUL r2,r2,r3
  LD r3,r0,#GQN+0
  LD r3,r3,4
  LD r4,r0,#GQN+29
  MUL r3,r4,r3
  ADD r2,r2,r3
  ADD r2,r2,r1
  LD r3,r0,#GQN+0
  LD r3,r3,22
  ADD r3,r3,r2
  ST r5,r3,0
  LD r1,r0,#GQN+30
  ADD r1,r1,r13
  ST r1,r0,#GQN+30
  JMP @gqn_td
gqn_hnext:
  LD r1,r0,#GQN+29
  ADD r1,r1,r13
  ST r1,r0,#GQN+29
  JMP @gqn_th
gqn_tnext:
  LD r1,r0,#GQN+25
  ADD r1,r1,r13
  ST r1,r0,#GQN+25
  JMP @gqn_tt

gqn_wo:
  ; Wo * concat + residual, per token
  ST r0,r0,#GQN+25
gqn_w:
  LD r1,r0,#GQN+25
  LD r2,r0,#GQN+0
  LD r2,r2,1
  CMP r1,r2
  JMP[GE] @gqn_ok
  LD r2,r0,#GQN+0
  LD r2,r2,5
  MUL r3,r1,r2
  ST r3,r0,#GQN+26       ; offm
  ; n=1: GQN+36 holds the ctxbuf pointer.  n>1: GQN+36 is zero and
  ; the transpose wrote the token-major concat buffer.
  LD r2,r0,#GQN+36
  CMP r2,r0
  JMP[EQ] @gqn_wo_concat
  ADD r2,r2,r3
  JMP @gqn_wo_dst
gqn_wo_concat:
  LD r2,r0,#GQN+0
  LD r2,r2,22
  ADD r2,r2,r3
gqn_wo_dst:
  ST r2,r0,#GQN+37
  ; out_t = out + offm
  LD r2,r0,#GQN+0
  LD r2,r2,23
  ADD r2,r2,r3
  ST r2,r0,#GQN+38
  LD r1,r0,#GQN+0
  LD r1,r1,12
  LD r2,r0,#GQN+0
  LD r2,r2,15
  LD r3,r0,#GQN+0
  LD r3,r3,16
  LD r4,r0,#GQN+37
  LD r5,r0,#GQN+38
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gqn_fail
  ; x_t += out_t
  LD r1,r0,#GQN+0
  LD r1,r1,7
  LD r2,r0,#GQN+26
  ADD r1,r1,r2
  LD r2,r0,#GQN+38
  LD r3,r0,#GQN+0
  LD r3,r3,5
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @gqn_fail
  LD r1,r0,#GQN+25
  ADD r1,r1,r13
  ST r1,r0,#GQN+25
  JMP @gqn_w

gqn_ok:
  MOVI r1,0
  JMP @gqn_out
gqn_fail:
  LA r1,0xFFFFFFFF
gqn_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

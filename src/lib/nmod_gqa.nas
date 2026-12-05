; nmod_gqa.nas - grouped-query attention, one token, n_q queries / n_kv KVs.
;
; Each query head has its own Wq; K/V are projected once per KV head and
; shared by the n_q/n_kv query heads in its group.  For one token the head
; contexts are contiguous in head order, which is the Wo input vector.
;
; Context (32 words):
;   +0 magic "GQAN" 0x4E415147       +1 n_tokens (must be 1)
;   +2 n_q                            +3 n_kv
;   +4 head_dim                       +5 model_dim (=n_q*head_dim)
;   +6 eps bits                       +7 x
;   +8 norm weight                    +9 Wq pointer array (n_q)
;   +10 Wk pointer array (n_kv)       +11 Wv pointer array (n_kv)
;   +12 Wo blocks                     +13 q rows (=head_dim)
;   +14 q blocks per row              +15 wo rows (=model_dim)
;   +16 wo blocks per row             +17 norm buffer
;   +18 Q buffer (n_q*head_dim)       +19 K buffer (n_kv*head_dim)
;   +20 V buffer                      +21 ctx buffer (n_q*head_dim)
;   +22 out buffer (model_dim)        +23..31 reserved
;
; API: nmod_gqa r1=ctx -> 0/-1
; Scratch 0x5620..0x563F.

.include "nmodel.nas"
.include "nmod_attn.nas"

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
  MOVI r3,1
  CMP r2,r3
  JMP[NE] @gqn_fail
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

  ; norm
  LD r1,r0,#GQN+0
  LD r2,r1,17
  ST r2,r0,#GQN+25
  LD r1,r1,7
  LD r2,r0,#GQN+0
  LD r2,r2,8
  LD r3,r0,#GQN+0
  LD r3,r3,5
  LD r4,r0,#GQN+0
  LD r4,r4,6
  LD r5,r0,#GQN+25
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @gqn_fail

  ; Q heads
  ST r0,r0,#GQN+26
gqn_q:
  LD r1,r0,#GQN+26
  LD r2,r0,#GQN+0
  LD r2,r2,2
  CMP r1,r2
  JMP[GE] @gqn_kv
  ; wq = Wq[h]
  LD r2,r0,#GQN+0
  LD r2,r2,9
  ADD r2,r2,r1
  LD r2,r2,0
  ST r2,r0,#GQN+27
  ; out = Qbuf + h*head_dim
  LD r2,r0,#GQN+0
  LD r2,r2,4
  MUL r3,r1,r2
  LD r4,r0,#GQN+0
  LD r4,r4,18
  ADD r4,r4,r3
  ST r4,r0,#GQN+28
  LD r1,r0,#GQN+27
  LD r2,r0,#GQN+0
  LD r2,r2,13
  LD r3,r0,#GQN+0
  LD r3,r3,14
  LD r4,r0,#GQN+25
  LD r5,r0,#GQN+28
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gqn_fail
  LD r1,r0,#GQN+26
  ADD r1,r1,r13
  ST r1,r0,#GQN+26
  JMP @gqn_q

gqn_kv:
  ST r0,r0,#GQN+26
gqn_k:
  LD r1,r0,#GQN+26
  LD r2,r0,#GQN+0
  LD r2,r2,3
  CMP r1,r2
  JMP[GE] @gqn_attn
  ; Wk[k]
  LD r2,r0,#GQN+0
  LD r2,r2,10
  ADD r2,r2,r1
  LD r2,r2,0
  ST r2,r0,#GQN+27
  ; out = Kbuf + k*head_dim
  LD r2,r0,#GQN+0
  LD r2,r2,4
  MUL r3,r1,r2
  LD r4,r0,#GQN+0
  LD r4,r4,19
  ADD r4,r4,r3
  ST r4,r0,#GQN+28
  LD r1,r0,#GQN+27
  LD r2,r0,#GQN+0
  LD r2,r2,13
  LD r3,r0,#GQN+0
  LD r3,r3,14
  LD r4,r0,#GQN+25
  LD r5,r0,#GQN+28
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gqn_fail
  ; Wv[k]
  LD r1,r0,#GQN+26
  LD r2,r0,#GQN+0
  LD r2,r2,11
  ADD r2,r2,r1
  LD r2,r2,0
  ST r2,r0,#GQN+27
  ; out = Vbuf + k*head_dim
  LD r2,r0,#GQN+0
  LD r2,r2,4
  MUL r3,r1,r2
  LD r4,r0,#GQN+0
  LD r4,r4,20
  ADD r4,r4,r3
  ST r4,r0,#GQN+28
  LD r1,r0,#GQN+27
  LD r2,r0,#GQN+0
  LD r2,r2,13
  LD r3,r0,#GQN+0
  LD r3,r3,14
  LD r4,r0,#GQN+25
  LD r5,r0,#GQN+28
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gqn_fail
  LD r1,r0,#GQN+26
  ADD r1,r1,r13
  ST r1,r0,#GQN+26
  JMP @gqn_k

gqn_attn:
  ST r0,r0,#GQN+26
gqn_h:
  LD r1,r0,#GQN+26
  LD r2,r0,#GQN+0
  LD r2,r2,2
  CMP r1,r2
  JMP[GE] @gqn_wo
  ; kv = h/group
  LD r2,r0,#GQN+24
  DIVU r3,r1,r2
  ST r3,r0,#GQN+29
  ; qbase = Qbuf + h*head_dim
  LD r2,r0,#GQN+0
  LD r2,r2,4
  MUL r3,r1,r2
  LD r4,r0,#GQN+0
  LD r4,r4,18
  ADD r4,r4,r3
  ST r4,r0,#GQN+30
  ; kbase = Kbuf + kv*head_dim
  LD r3,r0,#GQN+29
  MUL r3,r3,r2
  LD r4,r0,#GQN+0
  LD r4,r4,19
  ADD r4,r4,r3
  ST r4,r0,#GQN+31
  ; vbase = Vbuf + kv*head_dim
  LD r3,r0,#GQN+29
  MUL r3,r3,r2
  LD r4,r0,#GQN+0
  LD r4,r4,20
  ADD r4,r4,r3
  ST r4,r0,#GQN+32
  ; ctxbase = ctxbuf + h*head_dim
  LD r3,r0,#GQN+0
  LD r3,r3,4
  MUL r3,r1,r3
  LD r4,r0,#GQN+0
  LD r4,r4,21
  ADD r4,r4,r3
  ST r4,r0,#GQN+33
  LD r1,r0,#GQN+30
  LD r2,r0,#GQN+31
  LD r3,r0,#GQN+32
  MOVI r4,1
  LD r5,r0,#GQN+0
  LD r5,r5,4
  LD r6,r0,#GQN+33
  MOVI r7,1
  CALL @nmod_attn
  CMP r1,r0
  JMP[NE] @gqn_fail
  LD r1,r0,#GQN+26
  ADD r1,r1,r13
  ST r1,r0,#GQN+26
  JMP @gqn_h

gqn_wo:
  ; out = Wo * ctxbuf (model_dim words)
  LD r1,r0,#GQN+0
  LD r1,r1,12
  LD r2,r0,#GQN+0
  LD r2,r2,15
  LD r3,r0,#GQN+0
  LD r3,r3,16
  LD r4,r0,#GQN+0
  LD r4,r4,21
  LD r5,r0,#GQN+0
  LD r5,r5,22
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @gqn_fail
  ; x += out
  LD r1,r0,#GQN+0
  LD r1,r1,7
  LD r2,r0,#GQN+0
  LD r2,r2,22
  LD r3,r0,#GQN+0
  LD r3,r3,5
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @gqn_fail

  MOVI r1,0
  JMP @gqn_out
gqn_fail:
  LA r1,0xFFFFFFFF
gqn_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

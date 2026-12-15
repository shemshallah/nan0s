; nmodel_layer.nas - first composed transformer layer (one token, one head).
;
; This is the smallest honest layer composition: RMSNorm(x) -> V projection ->
; single-token attention context (= V) -> output projection -> residual ->
; RMSNorm -> gate/up projections -> SwiGLU -> down projection -> residual.
;
; It is explicitly single-token and single-head: multi-token causal attention
; and GQA remain separate gates.  The quantized matrices are 32-weight Q4_0
; blocks, one block per row (dim=32).  Callers can pass a different bpr when
; the projection width grows.
;
; Context (32 words, caller supplied):
;   +0 magic "NLY1" 0x31594C4E       +1 dim
;   +2 eps bits                     +3 x
;   +4 norm1 weight                 +5 V blocks
;   +6 Wo blocks                    +7 norm2 weight
;   +8 gate blocks                  +9 up blocks
;   +10 down blocks                 +11 rows
;   +12 blocks per row              +13 norm buffer
;   +14 gate buffer                 +15 up buffer
;   +16 out buffer                  +17..31 reserved
;
; API:
;   nmod_layer1 r1=ctx -> 0/-1
;   nmod_stack  r1=ctx array r2=count -> 0/-1
;
; Scratch 0x5520..0x552F (above nmodel 0x5400, nmodel_gguf 0x5500).

.include "nmodel.nas"

.equ NLY_MAGIC 0x31594C4E
.equ NLY 0x5520
.equ NLS 0x5530

nmod_layer1:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NLY+0
  LD r2,r1,0
  LA r3,#NLY_MAGIC
  CMP r2,r3
  JMP[NE] @nly_fail
  LD r2,r1,1
  CMP r2,r0
  JMP[LE] @nly_fail
  LD r2,r1,11
  CMP r2,r0
  JMP[LE] @nly_fail
  LD r2,r1,12
  CMP r2,r0
  JMP[LE] @nly_fail

  ; norm1(x, w1, dim, eps) -> norm
  LD r1,r0,#NLY+0
  LD r5,r1,13
  LD r4,r1,2
  LD r3,r1,1
  LD r2,r1,4
  LD r1,r1,3
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @nly_fail

  ; V = Wv * norm -> ctx[14] (temporary context)
  LD r1,r0,#NLY+0
  LD r5,r1,14
  LD r4,r1,13
  LD r3,r1,12
  LD r2,r1,11
  LD r1,r1,5
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nly_fail

  ; out = Wo * V
  LD r1,r0,#NLY+0
  LD r5,r1,16
  LD r4,r1,14
  LD r3,r1,12
  LD r2,r1,11
  LD r1,r1,6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nly_fail

  ; x += out
  LD r1,r0,#NLY+0
  LD r3,r1,1
  LD r2,r1,16
  LD r1,r1,3
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @nly_fail

  ; norm2(x, w2, dim, eps) -> norm
  LD r1,r0,#NLY+0
  LD r5,r1,13
  LD r4,r1,2
  LD r3,r1,1
  LD r2,r1,7
  LD r1,r1,3
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @nly_fail

  ; gate = Wgate * norm
  LD r1,r0,#NLY+0
  LD r5,r1,14
  LD r4,r1,13
  LD r3,r1,12
  LD r2,r1,11
  LD r1,r1,8
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nly_fail

  ; up = Wup * norm
  LD r1,r0,#NLY+0
  LD r5,r1,15
  LD r4,r1,13
  LD r3,r1,12
  LD r2,r1,11
  LD r1,r1,9
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nly_fail

  ; gate = silu(gate) * up
  LD r1,r0,#NLY+0
  LD r3,r1,1
  LD r2,r1,15
  LD r1,r1,14
  CALL @nmod_swiglu
  CMP r1,r0
  JMP[NE] @nly_fail

  ; out = Wdown * gate
  LD r1,r0,#NLY+0
  LD r5,r1,16
  LD r4,r1,14
  LD r3,r1,12
  LD r2,r1,11
  LD r1,r1,10
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nly_fail

  ; x += out
  LD r1,r0,#NLY+0
  LD r3,r1,1
  LD r2,r1,16
  LD r1,r1,3
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @nly_fail

  MOVI r1,0
  JMP @nly_out
nly_fail:
  LA r1,0xFFFFFFFF
nly_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; nmod_stack r1=context array r2=count -> 0/-1.  Each context is 32 words.
nmod_stack:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NLS+0
  ST r2,r0,#NLS+1
  CMP r2,r0
  JMP[LE] @nls_fail
  ST r0,r0,#NLS+2
nls_l:
  LD r1,r0,#NLS+2
  LD r2,r0,#NLS+1
  CMP r1,r2
  JMP[GE] @nls_ok
  MOVI r3,32
  MUL r3,r1,r3
  LD r4,r0,#NLS+0
  ADD r1,r4,r3
  CALL @nmod_layer1
  CMP r1,r0
  JMP[NE] @nls_fail
  LD r1,r0,#NLS+2
  ADD r1,r1,r13
  ST r1,r0,#NLS+2
  JMP @nls_l
nls_ok:
  MOVI r1,0
  JMP @nls_out
nls_fail:
  LA r1,0xFFFFFFFF
nls_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

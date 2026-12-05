; nmod_attn_layer.nas - multi-token one-head attention sublayer.
;
; For each token: RMSNorm -> Q/K/V projections (quantized GEMV) -> causal
; attention over the token set -> Wo projection -> residual.
;
; Context (32 words):
;   +0 magic "NAL1" 0x314C414E       +1 n_tokens (1..8)
;   +2 dim (1..64)                   +3 eps bits
;   +4 x tokens (n*dim)              +5 norm weight
;   +6 Wq blocks                     +7 Wk blocks
;   +8 Wv blocks                     +9 Wo blocks
;   +10 rows (=dim)                  +11 blocks per row
;   +12 norm buffer                  +13 Q buffer
;   +14 K buffer                     +15 V buffer
;   +16 ctx buffer                   +17 out buffer
;   +18..31 reserved
;
; API: nmod_attn_layer r1=ctx -> 0/-1
; Scratch 0x55C0..0x55DF.

.include "nmodel.nas"
.include "nmod_attn.nas"

.equ NAL_MAGIC 0x314C414E
.equ NAL 0x55C0

nmod_attn_layer:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NAL+0
  LD r2,r1,0
  LA r3,#NAL_MAGIC
  CMP r2,r3
  JMP[NE] @nal_fail
  LD r2,r1,1
  CMP r2,r0
  JMP[LE] @nal_fail
  LD r2,r1,2
  CMP r2,r0
  JMP[LE] @nal_fail

  ST r0,r0,#NAL+18
nal_t:
  LD r1,r0,#NAL+18
  LD r2,r0,#NAL+0
  LD r2,r2,1
  CMP r1,r2
  JMP[GE] @nal_attn
  LD r1,r0,#NAL+18
  LD r2,r0,#NAL+0
  LD r2,r2,2
  MUL r3,r1,r2
  ST r3,r0,#NAL+19

  LD r1,r0,#NAL+0
  LD r2,r1,4
  LD r3,r0,#NAL+19
  ADD r2,r2,r3
  ST r2,r0,#NAL+20
  LD r1,r0,#NAL+0
  LD r2,r1,12
  LD r3,r0,#NAL+19
  ADD r2,r2,r3
  ST r2,r0,#NAL+21

  LD r1,r0,#NAL+20
  LD r2,r0,#NAL+0
  LD r2,r2,5
  LD r3,r0,#NAL+0
  LD r3,r3,2
  LD r4,r0,#NAL+0
  LD r4,r4,3
  LD r5,r0,#NAL+21
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @nal_fail

  ; Q_t
  LD r1,r0,#NAL+0
  LD r1,r1,6
  LD r2,r0,#NAL+0
  LD r2,r2,10
  LD r3,r0,#NAL+0
  LD r3,r3,11
  LD r4,r0,#NAL+21
  LD r5,r0,#NAL+0
  LD r5,r5,13
  LD r6,r0,#NAL+19
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nal_fail

  ; K_t
  LD r1,r0,#NAL+0
  LD r1,r1,7
  LD r2,r0,#NAL+0
  LD r2,r2,10
  LD r3,r0,#NAL+0
  LD r3,r3,11
  LD r4,r0,#NAL+21
  LD r5,r0,#NAL+0
  LD r5,r5,14
  LD r6,r0,#NAL+19
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nal_fail

  ; V_t
  LD r1,r0,#NAL+0
  LD r1,r1,8
  LD r2,r0,#NAL+0
  LD r2,r2,10
  LD r3,r0,#NAL+0
  LD r3,r3,11
  LD r4,r0,#NAL+21
  LD r5,r0,#NAL+0
  LD r5,r5,15
  LD r6,r0,#NAL+19
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nal_fail

  LD r1,r0,#NAL+18
  ADD r1,r1,r13
  ST r1,r0,#NAL+18
  JMP @nal_t

nal_attn:
  LD r1,r0,#NAL+0
  LD r1,r1,13
  LD r2,r0,#NAL+0
  LD r2,r2,14
  LD r3,r0,#NAL+0
  LD r3,r3,15
  LD r4,r0,#NAL+0
  LD r4,r4,1
  LD r5,r0,#NAL+0
  LD r5,r5,2
  LD r6,r0,#NAL+0
  LD r6,r6,16
  MOVI r7,1
  CALL @nmod_attn
  CMP r1,r0
  JMP[NE] @nal_fail

  ST r0,r0,#NAL+18
nal_w:
  LD r1,r0,#NAL+18
  LD r2,r0,#NAL+0
  LD r2,r2,1
  CMP r1,r2
  JMP[GE] @nal_ok
  LD r1,r0,#NAL+18
  LD r2,r0,#NAL+0
  LD r2,r2,2
  MUL r3,r1,r2
  ST r3,r0,#NAL+19
  LD r1,r0,#NAL+0
  LD r2,r1,16
  LD r3,r0,#NAL+19
  ADD r2,r2,r3
  ST r2,r0,#NAL+22
  LD r1,r0,#NAL+0
  LD r2,r1,17
  LD r3,r0,#NAL+19
  ADD r2,r2,r3
  ST r2,r0,#NAL+23
  LD r1,r0,#NAL+0
  LD r1,r1,9
  LD r2,r0,#NAL+0
  LD r2,r2,10
  LD r3,r0,#NAL+0
  LD r3,r3,11
  LD r4,r0,#NAL+22
  LD r5,r0,#NAL+23
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nal_fail
  LD r1,r0,#NAL+0
  LD r1,r1,4
  LD r2,r0,#NAL+19
  ADD r1,r1,r2
  LD r2,r0,#NAL+23
  LD r3,r0,#NAL+0
  LD r3,r3,2
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @nal_fail
  LD r1,r0,#NAL+18
  ADD r1,r1,r13
  ST r1,r0,#NAL+18
  JMP @nal_w

nal_ok:
  MOVI r1,0
  JMP @nal_out
nal_fail:
  LA r1,0xFFFFFFFF
nal_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

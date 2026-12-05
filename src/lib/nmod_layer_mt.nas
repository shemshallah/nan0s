; nmod_layer_mt.nas - multi-token layer: attention sublayer + SwiGLU MLP.
;
; Composition:
;   nmod_attn_layer(ctx+5)                    (RMSNorm/QKV/causal/Wo/residual)
;   per token: RMSNorm -> gate/up -> SwiGLU -> down -> residual
;
; Attention context (32 words) is the NAL1 layout from nmod_attn_layer.nas.
;
; Parent context (32 words):
;   +0 magic "NML1" 0x314C4D4E       +1 n_tokens
;   +2 dim                           +3 eps bits
;   +4 x tokens                      +5 attention context ptr
;   +6 norm1 weight (attention)      +7 norm2 weight (MLP)
;   +8 Wgate blocks                  +9 Wup blocks
;   +10 Wdown blocks                 +11 rows
;   +12 blocks per row               +13 norm2 buffer
;   +14 gate buffer                  +15 up buffer
;   +16 out buffer                   +17..31 reserved
;
; API: nmod_layer_mt r1=ctx -> 0/-1
; Scratch 0x55E0..0x55EF.

.include "nmod_attn_layer.nas"

.equ NML_MAGIC 0x314C4D4E
.equ NML 0x55E0
.equ NMS 0x55F0

nmod_layer_mt:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NML+0
  LD r2,r1,0
  LA r3,#NML_MAGIC
  CMP r2,r3
  JMP[NE] @nml_fail
  LD r2,r1,1
  CMP r2,r0
  JMP[LE] @nml_fail
  LD r2,r1,2
  CMP r2,r0
  JMP[LE] @nml_fail

  ; attention half
  LD r1,r0,#NML+0
  LD r1,r1,5
  CALL @nmod_attn_layer
  CMP r1,r0
  JMP[NE] @nml_fail

  ; MLP half, per token
  ST r0,r0,#NML+18
nml_t:
  LD r1,r0,#NML+18
  LD r2,r0,#NML+0
  LD r2,r2,1
  CMP r1,r2
  JMP[GE] @nml_ok
  LD r1,r0,#NML+18
  LD r2,r0,#NML+0
  LD r2,r2,2
  MUL r3,r1,r2
  ST r3,r0,#NML+19       ; off

  ; norm2_t
  LD r1,r0,#NML+0
  LD r2,r1,13
  LD r3,r0,#NML+19
  ADD r2,r2,r3
  ST r2,r0,#NML+20
  LD r1,r0,#NML+0
  LD r1,r1,4
  LD r2,r0,#NML+19
  ADD r1,r1,r2
  LD r2,r0,#NML+0
  LD r2,r2,7
  LD r3,r0,#NML+0
  LD r3,r3,2
  LD r4,r0,#NML+0
  LD r4,r4,3
  LD r5,r0,#NML+20
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @nml_fail

  ; gate_t = Wgate * norm2_t
  LD r1,r0,#NML+0
  LD r1,r1,8
  LD r2,r0,#NML+0
  LD r2,r2,11
  LD r3,r0,#NML+0
  LD r3,r3,12
  LD r4,r0,#NML+20
  LD r5,r0,#NML+0
  LD r5,r5,14
  LD r6,r0,#NML+19
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nml_fail

  ; up_t = Wup * norm2_t
  LD r1,r0,#NML+0
  LD r1,r1,9
  LD r2,r0,#NML+0
  LD r2,r2,11
  LD r3,r0,#NML+0
  LD r3,r3,12
  LD r4,r0,#NML+20
  LD r5,r0,#NML+0
  LD r5,r5,15
  LD r6,r0,#NML+19
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nml_fail

  ; swiglu(gate_t, up_t, dim)
  LD r1,r0,#NML+0
  LD r1,r1,14
  LD r2,r0,#NML+19
  ADD r1,r1,r2
  LD r2,r0,#NML+0
  LD r2,r2,15
  LD r3,r0,#NML+19
  ADD r2,r2,r3
  LD r3,r0,#NML+0
  LD r3,r3,2
  CALL @nmod_swiglu
  CMP r1,r0
  JMP[NE] @nml_fail

  ; out_t = Wdown * gate_t
  LD r1,r0,#NML+0
  LD r1,r1,10
  LD r2,r0,#NML+0
  LD r2,r2,11
  LD r3,r0,#NML+0
  LD r3,r3,12
  LD r4,r0,#NML+0
  LD r4,r4,14
  LD r5,r0,#NML+19
  ADD r4,r4,r5
  LD r5,r0,#NML+0
  LD r5,r5,16
  LD r6,r0,#NML+19
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @nml_fail

  ; x_t += out_t
  LD r1,r0,#NML+0
  LD r1,r1,4
  LD r2,r0,#NML+19
  ADD r1,r1,r2
  LD r2,r0,#NML+0
  LD r2,r2,16
  LD r3,r0,#NML+19
  ADD r2,r2,r3
  LD r3,r0,#NML+0
  LD r3,r3,2
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @nml_fail

  LD r1,r0,#NML+18
  ADD r1,r1,r13
  ST r1,r0,#NML+18
  JMP @nml_t

nml_ok:
  MOVI r1,0
  JMP @nml_out
nml_fail:
  LA r1,0xFFFFFFFF
nml_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; nmod_layer_mt_stack r1=context array r2=count -> 0/-1.  Each context is 32 words.
nmod_layer_mt_stack:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NMS+0
  ST r2,r0,#NMS+1
  CMP r2,r0
  JMP[LE] @nms_fail
  ST r0,r0,#NMS+2
nms_l:
  LD r1,r0,#NMS+2
  LD r2,r0,#NMS+1
  CMP r1,r2
  JMP[GE] @nms_ok
  MOVI r3,32
  MUL r3,r1,r3
  LD r4,r0,#NMS+0
  ADD r1,r4,r3
  CALL @nmod_layer_mt
  CMP r1,r0
  JMP[NE] @nms_fail
  LD r1,r0,#NMS+2
  ADD r1,r1,r13
  ST r1,r0,#NMS+2
  JMP @nms_l
nms_ok:
  MOVI r1,0
  JMP @nms_out
nms_fail:
  LA r1,0xFFFFFFFF
nms_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

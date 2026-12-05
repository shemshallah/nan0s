; nmodel_layer_gguf.nas - first layer over parsed GGUF tensor records.
;
; Same composition as nmodel_layer.nas (one token, one head), but every
; projection is a GGUF tensor record dispatched by nmod_gemv_gguf_tensor,
; which converts the tensor and derives rows/blocks-per-row from its dims.
;
; Context (32 words):
;   +0 magic "NLY2" 0x324C594E       +1 dim
;   +2 eps bits                     +3 x
;   +4 norm1 weight                 +5 V record
;   +6 Wo record                    +7 norm2 weight
;   +8 gate record                  +9 up record
;   +10 down record                 +11 scratch blocks
;   +12 scratch capacity            +13 norm buffer
;   +14 gate buffer                 +15 up buffer
;   +16 out buffer                  +17..31 reserved
;
; API: nmod_layer1_gguf r1=ctx -> 0/-1
; Scratch 0x5540..0x555F.

.include "nmodel_layer.nas"
.include "nmodel_gguf.nas"

.equ NLG_MAGIC 0x324C594E
.equ NLG 0x5540

nmod_layer1_gguf:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NLG+0
  LD r2,r1,0
  LA r3,#NLG_MAGIC
  CMP r2,r3
  JMP[NE] @nlg_fail
  LD r2,r1,1
  CMP r2,r0
  JMP[LE] @nlg_fail
  LD r2,r1,12
  CMP r2,r0
  JMP[LE] @nlg_fail

  ; norm1
  LD r1,r0,#NLG+0
  LD r5,r1,13
  LD r4,r1,2
  LD r3,r1,1
  LD r2,r1,4
  LD r1,r1,3
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @nlg_fail

  ; V = tensor5 * norm -> gate buffer (temporary V)
  LD r1,r0,#NLG+0
  LD r5,r1,14
  LD r4,r1,13
  LD r3,r1,12
  LD r2,r1,11
  LD r1,r1,5
  CALL @nmod_gemv_gguf_tensor
  CMP r1,r0
  JMP[NE] @nlg_fail

  ; out = tensor6 * V
  LD r1,r0,#NLG+0
  LD r5,r1,16
  LD r4,r1,14
  LD r3,r1,12
  LD r2,r1,11
  LD r1,r1,6
  CALL @nmod_gemv_gguf_tensor
  CMP r1,r0
  JMP[NE] @nlg_fail

  ; x += out
  LD r1,r0,#NLG+0
  LD r3,r1,1
  LD r2,r1,16
  LD r1,r1,3
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @nlg_fail

  ; norm2
  LD r1,r0,#NLG+0
  LD r5,r1,13
  LD r4,r1,2
  LD r3,r1,1
  LD r2,r1,7
  LD r1,r1,3
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @nlg_fail

  ; gate = tensor8 * norm
  LD r1,r0,#NLG+0
  LD r5,r1,14
  LD r4,r1,13
  LD r3,r1,12
  LD r2,r1,11
  LD r1,r1,8
  CALL @nmod_gemv_gguf_tensor
  CMP r1,r0
  JMP[NE] @nlg_fail

  ; up = tensor9 * norm
  LD r1,r0,#NLG+0
  LD r5,r1,15
  LD r4,r1,13
  LD r3,r1,12
  LD r2,r1,11
  LD r1,r1,9
  CALL @nmod_gemv_gguf_tensor
  CMP r1,r0
  JMP[NE] @nlg_fail

  ; swiglu
  LD r1,r0,#NLG+0
  LD r3,r1,1
  LD r2,r1,15
  LD r1,r1,14
  CALL @nmod_swiglu
  CMP r1,r0
  JMP[NE] @nlg_fail

  ; out = tensor10 * gate
  LD r1,r0,#NLG+0
  LD r5,r1,16
  LD r4,r1,14
  LD r3,r1,12
  LD r2,r1,11
  LD r1,r1,10
  CALL @nmod_gemv_gguf_tensor
  CMP r1,r0
  JMP[NE] @nlg_fail

  ; x += out
  LD r1,r0,#NLG+0
  LD r3,r1,1
  LD r2,r1,16
  LD r1,r1,3
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @nlg_fail

  MOVI r1,0
  JMP @nlg_out
nlg_fail:
  LA r1,0xFFFFFFFF
nlg_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

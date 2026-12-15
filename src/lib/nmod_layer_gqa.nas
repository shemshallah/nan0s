; nmod_layer_gqa.nas - GQA attention + SwiGLU MLP multi-token layer.
;
; Composition:
;   nmod_gqa(ctx+5)                           (Q/K/V, shared KV, concat, Wo, residual)
;   per token: RMSNorm -> gate/up -> SwiGLU -> down -> residual
;
; Parent context (32 words):
;   +0 magic "LGA1" 0x3141474C       +1 n_tokens
;   +2 model_dim                     +3 eps bits
;   +4 x tokens                      +5 GQA context ptr
;   +6 norm2 weight                  +7 Wgate
;   +8 Wup                           +9 Wdown
;   +10 rows (=model_dim)            +11 blocks per row
;   +12 norm2 buffer                 +13 gate buffer
;   +14 up buffer                    +15 out buffer
;   +16..31 reserved
;
; API:
;   nmod_layer_gqa r1=ctx -> 0/-1
;   nmod_layer_gqa_stack r1=ctx array r2=count -> 0/-1
; Scratch 0x5650..0x566F.

.include "nmod_gqa.nas"

.equ LGA_MAGIC 0x3141474C
.equ LGA 0x5650

nmod_layer_gqa:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#LGA+0
  LD r2,r1,0
  LA r3,#LGA_MAGIC
  CMP r2,r3
  JMP[NE] @lga_fail
  LD r2,r1,1
  CMP r2,r0
  JMP[LE] @lga_fail
  LD r2,r1,2
  CMP r2,r0
  JMP[LE] @lga_fail

  ; GQA half
  LD r1,r0,#LGA+0
  LD r1,r1,5
  CALL @nmod_gqa
  CMP r1,r0
  JMP[NE] @lga_fail

  ; MLP half per token
  ST r0,r0,#LGA+16
lga_t:
  LD r1,r0,#LGA+16
  LD r2,r0,#LGA+0
  LD r2,r2,1
  CMP r1,r2
  JMP[GE] @lga_ok
  LD r1,r0,#LGA+16
  LD r2,r0,#LGA+0
  LD r2,r2,2
  MUL r3,r1,r2
  ST r3,r0,#LGA+17       ; off
  ; norm2_t
  LD r1,r0,#LGA+0
  LD r2,r1,12
  LD r3,r0,#LGA+17
  ADD r2,r2,r3
  ST r2,r0,#LGA+18
  LD r1,r1,4
  LD r2,r0,#LGA+17
  ADD r1,r1,r2
  LD r2,r0,#LGA+0
  LD r2,r2,6
  LD r3,r0,#LGA+0
  LD r3,r3,2
  LD r4,r0,#LGA+0
  LD r4,r4,3
  LD r5,r0,#LGA+18
  CALL @nmod_rmsnorm
  CMP r1,r0
  JMP[NE] @lga_fail
  ; gate_t
  LD r1,r0,#LGA+0
  LD r1,r1,7
  LD r2,r0,#LGA+0
  LD r2,r2,10
  LD r3,r0,#LGA+0
  LD r3,r3,11
  LD r4,r0,#LGA+18
  LD r5,r0,#LGA+0
  LD r5,r5,13
  LD r6,r0,#LGA+17
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @lga_fail
  ; up_t
  LD r1,r0,#LGA+0
  LD r1,r1,8
  LD r2,r0,#LGA+0
  LD r2,r2,10
  LD r3,r0,#LGA+0
  LD r3,r3,11
  LD r4,r0,#LGA+18
  LD r5,r0,#LGA+0
  LD r5,r5,14
  LD r6,r0,#LGA+17
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @lga_fail
  ; swiglu
  LD r1,r0,#LGA+0
  LD r1,r1,13
  LD r2,r0,#LGA+17
  ADD r1,r1,r2
  LD r2,r0,#LGA+0
  LD r2,r2,14
  LD r3,r0,#LGA+17
  ADD r2,r2,r3
  LD r3,r0,#LGA+0
  LD r3,r3,2
  CALL @nmod_swiglu
  CMP r1,r0
  JMP[NE] @lga_fail
  ; down_t
  LD r1,r0,#LGA+0
  LD r1,r1,9
  LD r2,r0,#LGA+0
  LD r2,r2,10
  LD r3,r0,#LGA+0
  LD r3,r3,11
  LD r4,r0,#LGA+0
  LD r4,r4,13
  LD r5,r0,#LGA+17
  ADD r4,r4,r5
  LD r5,r0,#LGA+0
  LD r5,r5,15
  LD r6,r0,#LGA+17
  ADD r5,r5,r6
  CALL @nq4_gemv_n
  CMP r1,r0
  JMP[NE] @lga_fail
  ; x_t += out_t
  LD r1,r0,#LGA+0
  LD r1,r1,4
  LD r2,r0,#LGA+17
  ADD r1,r1,r2
  LD r2,r0,#LGA+0
  LD r2,r2,15
  LD r3,r0,#LGA+17
  ADD r2,r2,r3
  LD r3,r0,#LGA+0
  LD r3,r3,2
  CALL @nmod_add
  CMP r1,r0
  JMP[NE] @lga_fail
  LD r1,r0,#LGA+16
  ADD r1,r1,r13
  ST r1,r0,#LGA+16
  JMP @lga_t

lga_ok:
  MOVI r1,0
  JMP @lga_out
lga_fail:
  LA r1,0xFFFFFFFF
lga_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; nmod_layer_gqa_stack r1=ctx array r2=count -> 0/-1.
nmod_layer_gqa_stack:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#LGA+20
  ST r2,r0,#LGA+21
  CMP r2,r0
  JMP[LE] @lgas_fail
  ST r0,r0,#LGA+22
lgas_l:
  LD r1,r0,#LGA+22
  LD r2,r0,#LGA+21
  CMP r1,r2
  JMP[GE] @lgas_ok
  MOVI r3,32
  MUL r3,r1,r3
  LD r4,r0,#LGA+20
  ADD r1,r4,r3
  CALL @nmod_layer_gqa
  CMP r1,r0
  JMP[NE] @lgas_fail
  LD r1,r0,#LGA+22
  ADD r1,r1,r13
  ST r1,r0,#LGA+22
  JMP @lgas_l
lgas_ok:
  MOVI r1,0
  JMP @lgas_out
lgas_fail:
  LA r1,0xFFFFFFFF
lgas_out:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

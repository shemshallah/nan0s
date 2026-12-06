; nmod_rope.nas - rotary position embedding over head-major Q/K buffers.
;
; Layout: buffer[(h*n_tokens + t)*head_dim + d], one f32 per guest word.
; Table: tab[(pos*(head_dim/2) + i)*2 + {0,1}] = cos, sin for pair i.
; Usage: nmod_rope r1=buf r2=n r3=heads r4=head_dim r5=pos0 r6=table.
; Scratch 0x5660..0x567F.

.equ ROP 0x5660

nmod_rope:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#ROP+0
  ST r2,r0,#ROP+1
  ST r3,r0,#ROP+2
  ST r4,r0,#ROP+3
  ST r5,r0,#ROP+4
  ST r6,r0,#ROP+5
  ST r0,r0,#ROP+6          ; h
rop_h:
  LD r1,r0,#ROP+6
  LD r2,r0,#ROP+2
  CMP r1,r2
  JMP[GE] @rop_done
  ST r0,r0,#ROP+7          ; t
rop_t:
  LD r1,r0,#ROP+7
  LD r2,r0,#ROP+1
  CMP r1,r2
  JMP[GE] @rop_hn
  LD r3,r0,#ROP+4
  ADD r3,r3,r1
  ST r3,r0,#ROP+8          ; pos
  LD r3,r0,#ROP+6
  LD r4,r0,#ROP+1
  MUL r3,r3,r4
  ADD r3,r3,r1
  LD r4,r0,#ROP+3
  MUL r3,r3,r4
  LD r4,r0,#ROP+0
  ADD r3,r4,r3
  ST r3,r0,#ROP+9          ; row
  ST r0,r0,#ROP+10         ; i
rop_i:
  LD r1,r0,#ROP+10
  LD r2,r0,#ROP+3
  MOVI r3,1
  SHR r2,r2,1
  CMP r1,r2
  JMP[GE] @rop_tn
  ; tab index = (pos*half + i)*2
  LD r2,r0,#ROP+3
  MOVI r3,1
  SHR r2,r2,1
  LD r4,r0,#ROP+8
  MUL r2,r4,r2
  ADD r2,r2,r1
  SHL r2,r2,1
  LD r4,r0,#ROP+5
  ADD r4,r4,r2
  LD r5,r4,0               ; cos
  LD r6,r4,1               ; sin
  ; elem = row + 2*i
  LD r4,r0,#ROP+9
  SHL r2,r1,1
  ADD r4,r4,r2
  LD r7,r4,0               ; x0
  LD r8,r4,1               ; x1
  FMUL r9,r7,r5
  FMUL r10,r8,r6
  FSUB r9,r9,r10
  FMUL r10,r7,r6
  FMUL r11,r8,r5
  FADD r10,r10,r11
  ST r9,r4,0
  ST r10,r4,1
  LD r1,r0,#ROP+10
  ADD r1,r1,r13
  ST r1,r0,#ROP+10
  JMP @rop_i
rop_tn:
  LD r1,r0,#ROP+7
  ADD r1,r1,r13
  ST r1,r0,#ROP+7
  JMP @rop_t
rop_hn:
  LD r1,r0,#ROP+6
  ADD r1,r1,r13
  ST r1,r0,#ROP+6
  JMP @rop_h
rop_done:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

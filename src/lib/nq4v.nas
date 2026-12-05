; nq4v.nas - pure-NaN Q4xQ8 vector dot using VDP4B4.
;
; Layout for one 128-weight chunk:
;   weights 64 bytes: 4 Q4_0 16-byte payloads concatenated (no scales)
;   acts    128 bytes: a0[64], a1[64]; lane i uses a0[4i..4i+3] then
;           a1[4i..4i+3] (the 8 activations for that lane)
;   scales  4 f32: product of the Q4 block scale and the Q8 block scale
;   out     one f32
;
; The Q4 nibbles are signed (0..15 -> -8..7); the Q8 activations are signed
; int8.  VDP4B4 computes 16 int32 lane sums in one guest instruction; the
; reduce applies the per-block scale.
;
; API: nq4v_dot128 r1=weights byte ptr r2=acts byte ptr r3=scales word ptr
;      r4=out word ptr -> 0/-1.
; Scratch 0x6F80..0x6F8F.

.equ NQV 0x6F80

nq4v_dot128:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r0,#NQV+0
  ST r2,r0,#NQV+1
  ST r3,r0,#NQV+2
  ST r4,r0,#NQV+3

  LD r1,r0,#NQV+0
  VLOAD r1,r1
  LD r1,r0,#NQV+1
  VLOAD r2,r1
  ADDI r1,r1,64
  VLOAD r3,r1
  VDP4B4 r4,r1,r2

  MOVI r8,0
  LD r7,r0,#NQV+2

  LD r6,r7,0
  VGET r5,r4,0
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,1
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,2
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,3
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5

  LD r6,r7,1
  VGET r5,r4,4
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,5
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,6
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,7
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5

  LD r6,r7,2
  VGET r5,r4,8
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,9
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,10
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,11
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5

  LD r6,r7,3
  VGET r5,r4,12
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,13
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,14
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5
  VGET r5,r4,15
  CVTIF r5,r5
  FMUL r5,r5,r6
  FADD r8,r8,r5

  LD r4,r0,#NQV+3
  ST r8,r4,0
  MOVI r1,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; cfgpatch3_run.nas - set the core policy word (760) to 3, in NaN.
; The C oracle (and mkimg) address guest payload bytes 4 per word: a guest
; loaded with --load-bytes 0x400000 starts at word 0x400000>>2 = 0x100000.
.org 0
JMP @main
.org 0x1000
main:
  MOVI r13,1
  LA r14,0x80000
  MOVI r2,3
  LA r3,0x400000
  SHR r3,r3,2
  MOVI r4,1520
  ADD r3,r3,r4
  ST r2,r3,0
  HALT

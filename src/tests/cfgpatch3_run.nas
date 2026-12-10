; cfgpatch3_run.nas - set the core policy word (760) to 3, in NaN.
.org 0
JMP @main
.org 0x1000
main:
  MOVI r13,1
  LA r14,0x80000
  MOVI r2,3
  LA r3,0x400000
  SHR r3,r3,3
  MOVI r4,760
  ADD r3,r3,r4
  ST r2,r3,0
  HALT

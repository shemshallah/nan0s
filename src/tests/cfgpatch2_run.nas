; cfgpatch2_run.nas - set the core policy word (760) to 2, in NaN.
; The guest image is a byte stream: 8 bytes per word, payload byte 0 of word
; W at stream byte W*8+2.  Byte space (STB) addresses 4 payload bytes per
; word, so this patches both the C oracle and the native cores.
.org 0
JMP @main
.org 0x1000
main:
  MOVI r13,1
  LA r14,0x80000
  MOVI r2,2
  LA r3,0x400000
  ADDI r3,r3,6082
  STB r2,r3,0
  HALT

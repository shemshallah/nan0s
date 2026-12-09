; dd_nan_run.nas - NaN-native byte copy / zero-fill engine for tools/dd_nan.sh.
;
; Params at byte 0x40E0: mode (0 copy, 1 zero-fill), then length, each u32 LE.
; Copy reads byte 0x400000 (host --load-bytes) and writes the result at byte
; 0x8000000; zero-fill writes zeros there.  The host dumps exactly LEN bytes.
.org 0
JMP @main
main:
  MOVI r13,1
  LA r14,0x600000

  ; mode
  LA r4,0x40E0
  LDB r5,r4,0
  LDB r6,r4,1
  SHL r6,r6,8
  ADD r5,r5,r6
  LDB r6,r4,2
  SHL r6,r6,16
  ADD r5,r5,r6
  LDB r6,r4,3
  SHL r6,r6,24
  ADD r5,r5,r6
  ; length
  LDB r7,r4,4
  LDB r6,r4,5
  SHL r6,r6,8
  ADD r7,r7,r6
  LDB r6,r4,6
  SHL r6,r6,16
  ADD r7,r7,r6
  LDB r6,r4,7
  SHL r6,r6,24
  ADD r7,r7,r6
  ; src offset
  LDB r10,r4,8
  LDB r6,r4,9
  SHL r6,r6,8
  ADD r10,r10,r6
  LDB r6,r4,10
  SHL r6,r6,16
  ADD r10,r10,r6
  LDB r6,r4,11
  SHL r6,r6,24
  ADD r10,r10,r6
  ; dst offset
  LDB r11,r4,12
  LDB r6,r4,13
  SHL r6,r6,8
  ADD r11,r11,r6
  LDB r6,r4,14
  SHL r6,r6,16
  ADD r11,r11,r6
  LDB r6,r4,15
  SHL r6,r6,24
  ADD r11,r11,r6

  CMP r7,r0
  JMP[EQ] @done
  LA r8,0x400000
  ADD r8,r8,r10
  LA r9,0x8000000
  ADD r9,r9,r11
  CMP r5,r13
  JMP[EQ] @zero_l
copy_l:
  LDB r1,r8,0
  STB r1,r9,0
  ADDI r8,r8,1
  ADDI r9,r9,1
  SUB r7,r7,r13
  CMP r7,r0
  JMP[NE] @copy_l
  JMP @done
zero_l:
  STB r0,r9,0
  ADDI r9,r9,1
  SUB r7,r7,r13
  CMP r7,r0
  JMP[NE] @zero_l
done:
  MOVI r1,80
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

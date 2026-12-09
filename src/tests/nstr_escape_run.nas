; nstr_escape_run.nas - escape a text file for a .str directive.
;
; Input: raw bytes at byte 0x400000; length LE32 at 0x20000.
; Output: bytes at 0x1000000 with backslash and double quote escaped the way
;         rootfs_seed.sh used to do with awk; output length LE32 at 0x20010.
.org 0
JMP @main
.org 0x1000
main:
  MOVI r0,0
  MOVI r13,1

  ; input length
  LA r4,0x20000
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

  LA r8,0x400000
  LA r9,0x1000000
  MOVI r10,0
  MOVI r11,0
loop:
  CMP r11,r5
  JMP[GE] @done
  ADD r12,r8,r11
  LDB r1,r12,0
  MOVI r2,92
  CMP r1,r2
  JMP[EQ] @esc
  MOVI r2,34
  CMP r1,r2
  JMP[EQ] @esc
  MOVI r2,10
  CMP r1,r2
  JMP[EQ] @nl
  ADD r12,r9,r10
  STB r1,r12,0
  ADD r10,r10,r13
  ADD r11,r11,r13
  JMP @loop
esc:
  ADD r12,r9,r10
  MOVI r2,92
  STB r2,r12,0
  ADD r10,r10,r13
  ADD r12,r9,r10
  STB r1,r12,0
  ADD r10,r10,r13
  ADD r11,r11,r13
  JMP @loop
nl:
  ADD r12,r9,r10
  MOVI r2,92
  STB r2,r12,0
  ADD r10,r10,r13
  ADD r12,r9,r10
  MOVI r2,110
  STB r2,r12,0
  ADD r10,r10,r13
  ADD r11,r11,r13
  JMP @loop
done:
  LA r4,0x20010
  ADD r1,r10,r0
  STB r1,r4,0
  SHR r1,r1,8
  STB r1,r4,1
  SHR r1,r1,8
  STB r1,r4,2
  SHR r1,r1,8
  STB r1,r4,3
  MOVI r1,80
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

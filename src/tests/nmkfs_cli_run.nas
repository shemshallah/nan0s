; nmkfs_cli_run.nas - NaN-native .include flatten + NaNFS image builder CLI.
;
; Input: source text bytes at byte address 0x400000; byte length as LE32 at
;        0x20000 (host --load-bytes).  Includes are expanded by the host
;        launcher; nflat.nas then strips comments/blank lines and trims.
; Output: NaNFS image bytes at byte 0x200000; image length as LE32 at 0x20010.
;        Prints P on success, F on failure.
.org 0
JMP @main
.org 0x1000
.include "../lib/nflat.nas"
.include "../lib/nmkfs.nas"
main:
  MOVI r0,0
  MOVI r13,1
  LA r14,0x200000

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

  ; bytes at 0x400000 -> one char per word at word 0x400000
  MOVI r11,0
conv_l:
  CMP r11,r5
  JMP[GE] @conv_d
  LA r6,0x400000
  ADD r6,r6,r11
  LDB r1,r6,0
  LA r7,0x400000
  ADD r7,r7,r11
  ST r1,r7,0
  ADD r11,r11,r13
  JMP @conv_l
conv_d:

  ; nflat file table: [count=1, name, name_len, data, data_len]
  LA r8,0x3000
  MOVI r1,1
  ST r1,r8,0
  LA r1,0x3100
  ST r1,r8,1
  MOVI r1,1
  ST r1,r8,2
  LA r1,0x400000
  ST r1,r8,3
  ADD r1,r5,r0
  ST r1,r8,4
  LA r9,0x3100
  MOVI r1,120
  ST r1,r9,0

  ; nflat_run(table, 0, out, cap, path, pathcap, line, linecap)
  LA r1,0x3000
  MOVI r2,0
  LA r3,0x800000
  LA r4,0x100000
  LA r5,0x3200
  MOVI r6,512
  LA r7,0x3400
  MOVI r8,4096
  CALL @nflat_run
  MOVI r0,0
  CMP r2,r0
  JMP[EQ] @nf_ok
  MOVI r1,69
  PUTC r1
  MOVI r1,48
  ADD r1,r1,r2
  PUTC r1
  MOVI r1,10
  PUTC r1
  JMP @fail
nf_ok:

  ; nmkfs_run(flat, len, out bytes)
  ADD r2,r1,r0
  LA r1,0x800000
  LA r3,0x200000
  CALL @nmkfs_run
  CMP r2,r0
  JMP[EQ] @nm_ok
  MOVI r1,77
  PUTC r1
  MOVI r1,48
  ADD r1,r1,r2
  PUTC r1
  MOVI r1,10
  PUTC r1
  JMP @fail
nm_ok:

  ; image length LE32
  LA r4,0x20010
  ADD r1,r1,r0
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
fail:
  MOVI r1,70
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT

; mkimg_cli_run.nas - --load-bytes front end for the NaN image packer.
;
; Host loads the guest .nan bytes at byte 0x400000 (64 MiB source window) and
; optional gold hex bytes at byte 0x4400000.  The packer parses those byte
; streams in place; no staging copy and no fixed state overlap.  Outputs:
;   boot  66048 bytes at byte 0x6400000
;   guest 8*LMAX   at byte 0xA800000
;   LMAX          word 0xF0909 (peek/count pass)
; Work arrays: GBY word 0x1500000, W0 0x1A00000, W1 0x2200000.
; Requires --mem 512 (256 MiB C payload = 64M words); LMAX may reach 8M.
.org 0
JMP @main
.org 0x1000
.include "../lib/mkimg_bytes.nas"

main:
  MOVI r13,1
  LA r14,0xE0000

  ; guest length: NUL-terminated load at byte 0x400000
  LA r1,0x400000
  CALL @mk_scan0
  ADD r4,r1,r0
  CMP r4,r0
  JMP[EQ] @fail

  ; gold length: optional NUL-terminated load at byte 0x4400000
  LA r1,0x4400000
  CALL @mk_scan0
  ADD r2,r1,r0
  LA r1,0x4400000
  LA r3,0x400000
  LA r5,0x6400000
  LA r6,0xA800000
  LA r7,@work
  CALL @mkimg_notoc_bytes_run
  CMP r2,r0
  JMP[NE] @fail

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

; mk_scan0: r1=byte ptr -> r1=NUL-terminated length
mk_scan0:
  ADD r2,r1,r0
mks_l:
  LDB r3,r2,0
  CMP r3,r0
  JMP[EQ] @mks_d
  ADDI r2,r2,1
  JMP @mks_l
mks_d:
  SUB r1,r2,r1
  RET

work:
 .word 0x1500000,0x1A00000,0x2200000

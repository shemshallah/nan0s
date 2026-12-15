; a64_storage_test.nas - ATA PIO port surface over the A64 virtio block device.
; Reads sector 0 (magic "NANSTOR1"), writes sector 3 with a pattern and reads
; it back.  Prints 'P' or 'F'.
.org 0
JMP @main
.org 0x1000
main:
  MOVI r13,1
  LA r14,0x80000
  MOVI r1,0
  LA r2,0x3000
  CALL @rd
  CMP r1,r0
  JMP[EQ] @fail
  LA r3,0x3000
  LD r4,r3,0
  MOVI r5,0x4E
  BOOL.8 r4,r4,r5
  CMP r4,r5
  JMP[NE] @fail
  LA r6,0x4000
  MOVI r7,0x4344
  MOVHI r7,0x4142
  MOVI r8,128
wl:
  ST r7,r6,0
  ADD r6,r6,r13
  SUB r8,r8,r13
  CMP r8,r0
  JMP[NE] @wl
  MOVI r1,3
  LA r2,0x4000
  CALL @wr
  CMP r1,r0
  JMP[EQ] @fail
  LA r6,0x3000
  MOVI r8,128
cl:
  ST r0,r6,0
  ADD r6,r6,r13
  SUB r8,r8,r13
  CMP r8,r0
  JMP[NE] @cl
  MOVI r1,3
  LA r2,0x3000
  CALL @rd
  CMP r1,r0
  JMP[EQ] @fail
  LA r3,0x3000
  LD r4,r3,0
  MOVI r5,0x4344
  MOVHI r5,0x4142
  CMP r4,r5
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

; rd: r1=LBA, r2=buffer -> r1=1 ok
rd:
  ST r15,r0,@rd_ret
  ADD r10,r1,r0
  ADD r11,r2,r0
  CALL @lba_set
  MOVI r1,0x1F7
  MOVI r2,0x20
  OUTB r2,r1
  CALL @busy_wait
  CMP r1,r0
  JMP[EQ] @rd_bad
  MOVI r1,0x1F0
  MOVI r12,128
rd_l:
  INW r3,r1
  INW r4,r1
  SHL r4,r4,16
  BOOL.14 r3,r3,r4
  ST r3,r11,0
  ADD r11,r11,r13
  SUB r12,r12,r13
  JMP[NE] @rd_l
  MOVI r1,1
  JMP @rd_out
rd_bad:
  MOVI r1,0
rd_out:
  LD r15,r0,@rd_ret
  RET
rd_ret:
.word 0

; wr: r1=LBA, r2=buffer -> r1=1 ok
wr:
  ST r15,r0,@wr_ret
  ADD r10,r1,r0
  ADD r11,r2,r0
  CALL @lba_set
  MOVI r1,0x1F7
  MOVI r2,0x30
  OUTB r2,r1
  CALL @busy_wait
  CMP r1,r0
  JMP[EQ] @wr_bad
  MOVI r1,0x1F0
  MOVI r12,128
wr_l:
  LD r3,r11,0
  MOVI r4,0xFFFF
  BOOL.8 r5,r3,r4
  OUTW r5,r1
  SHR r5,r3,16
  OUTW r5,r1
  ADD r11,r11,r13
  SUB r12,r12,r13
  JMP[NE] @wr_l
  MOVI r1,1
  JMP @wr_out
wr_bad:
  MOVI r1,0
wr_out:
  LD r15,r0,@wr_ret
  RET
wr_ret:
.word 0

; lba_set: r10=LBA -> drive/count/LBA ports
lba_set:
  MOVI r1,0x1F6
  MOVI r2,0xE0
  SHR r3,r10,24
  MOVI r4,15
  BOOL.8 r3,r3,r4
  BOOL.14 r2,r2,r3
  OUTB r2,r1
  MOVI r1,0x1F2
  MOVI r2,1
  OUTB r2,r1
  MOVI r1,0x1F3
  MOVI r2,255
  BOOL.8 r2,r10,r2
  OUTB r2,r1
  MOVI r1,0x1F4
  SHR r3,r10,8
  MOVI r2,255
  BOOL.8 r2,r3,r2
  OUTB r2,r1
  MOVI r1,0x1F5
  SHR r3,r10,16
  MOVI r2,255
  BOOL.8 r2,r3,r2
  OUTB r2,r1
  RET

; busy_wait -> r1=1 when DRQ is set and BSY/ERR are clear
busy_wait:
  ST r15,r0,@bw_ret
  LA r4,0x100000
bw_l:
  MOVI r1,0x1F7
  INB r2,r1
  MOVI r3,0x80
  BOOL.8 r5,r2,r3
  CMP r5,r0
  JMP[NE] @bw_next
  MOVI r3,0x08
  BOOL.8 r5,r2,r3
  CMP r5,r0
  JMP[NE] @bw_ok
bw_next:
  SUB r4,r4,r13
  CMP r4,r0
  JMP[EQ] @bw_bad
  JMP @bw_l
bw_ok:
  MOVI r1,1
  JMP @bw_out
bw_bad:
  MOVI r1,0
bw_out:
  LD r15,r0,@bw_ret
  RET
bw_ret:
.word 0

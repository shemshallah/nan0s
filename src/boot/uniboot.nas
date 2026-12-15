; uniboot.nas - NaN-native NANUNI1 two-stage boot manager.
;
; Stage 1 is loaded by the native core at guest word 0.  It validates the
; NANUNI1 header at LBA 240, reads the shared guest payload from the header's
; guest LBA using the guest ATA driver, checks its SHA-256 against the header,
; then jumps to payload word 0.
;
; The loader code lives at word 0x1100 so the payload (up to 4096 words) can
; overwrite the low words while this code keeps running.
.org 0
  LA r1,@main
  JMPR r1

.org 0x1100
.include "../lib/ata.nas"
.include "../lib/sha256.nas"
.equ HDRBUF  0x1500
.equ HDRCOPY 0x1000
.equ GOTDIG  0x7F00
.equ HASHBUF 0x8000
main:
  MOVI r13,1
  LA r14,0x7000
  ST r0,r0,@hpos
  MOVI r1,240
  LA r2,#HDRBUF
  CALL @ata_read28
  CMP r1,r0
  JMP[EQ] @fail
  ; The manifest-signed stage-1 image carries a copy of the header at 0x1000.
  ; Compare all 512 bytes before trusting guest_lba, guest_bytes or the SHA.
  MOVI r5,0
  LA r6,#HDRBUF
  LA r7,#HDRCOPY
hdr_cmp:
  MOVI r1,128
  CMP r5,r1
  JMP[GE] @hdr_ok
  ADD r1,r6,r5
  LD r2,r1,0
  ADD r1,r7,r5
  LD r3,r1,0
  CMP r2,r3
  JMP[NE] @fail
  ADD r5,r5,r13
  JMP @hdr_cmp
hdr_ok:
  LA r3,#HDRBUF
  ; magic NANUNI1\0, four bytes per guest word
  LD r4,r3,0
  MOVI r5,0x414E
  MOVHI r5,0x554E
  CMP r4,r5
  JMP[NE] @fail
  LD r4,r3,1
  MOVI r5,0x494E
  MOVHI r5,0x0031
  CMP r4,r5
  JMP[NE] @fail
  ; version == 1
  LD r4,r3,2
  CMP r4,r13
  JMP[NE] @fail
  ; adapter count == 3
  LD r4,r3,15
  MOVI r5,3
  CMP r4,r5
  JMP[NE] @fail
  ; guest LBA and byte count
  LD r7,r3,4
  LD r4,r3,5
  ST r4,r0,@plen
  SHR r4,r4,3          ; guest words
  MOVI r5,63
  ADD r4,r4,r5
  SHR r8,r4,6          ; sectors
  CMP r8,r0
  JMP[EQ] @fail
  MOVI r9,0            ; destination word
load:
  CMP r8,r0
  JMP[EQ] @loaded
  ADD r1,r7,r0
  ADD r2,r9,r0
  CALL @ata_read_guest
  CMP r1,r0
  JMP[EQ] @fail
  ADD r7,r7,r13
  MOVI r1,64
  ADD r9,r9,r1
  SUB r8,r8,r13
  JMP @load
loaded:
  ; SHA-256 over the raw payload bytes, one char per word.
  LA r1,#HASHBUF
  LD r2,r0,@plen
  LA r3,#GOTDIG
  CALL @sha256
  ; compare the 32 digest chars with the header SHA field at byte 0x18
  MOVI r5,0
  LA r6,#GOTDIG
  LA r7,#HDRBUF
  SHL r7,r7,2
  ADDI r7,r7,24
hcmp:
  MOVI r1,32
  CMP r5,r1
  JMP[GE] @hok
  ADD r1,r6,r5
  LD r2,r1,0
  ADD r1,r7,r5
  LDB r3,r1,0
  CMP r2,r3
  JMP[NE] @fail
  ADD r5,r5,r13
  JMP @hcmp
hok:
  LA r1,@s_pass
  CALL @puts
  JMPR r0
fail:
  LA r1,@s_fail
  CALL @puts
  HALT

; ata_read_guest: r1=LBA, r2=destination word.  Reads one sector, stores 64
; guest words and appends all 8 raw bytes per word to HASHBUF.
ata_read_guest:
  ST r15,r0,@arg_ret
  ADD r10,r1,r0
  ADD r11,r2,r0
  MOVI r1,#ATA_DRIVE
  MOVI r2,0xE0
  SHR r3,r10,24
  MOVI r4,15
  BOOL.8 r3,r3,r4
  BOOL.14 r2,r2,r3
  OUTB r2,r1
  CALL @ata_delay
  MOVI r1,#ATA_SECCOUNT
  MOVI r2,1
  OUTB r2,r1
  MOVI r1,#ATA_LBA0
  MOVI r2,255
  BOOL.8 r2,r10,r2
  OUTB r2,r1
  MOVI r1,#ATA_LBA1
  SHR r3,r10,8
  MOVI r2,255
  BOOL.8 r2,r3,r2
  OUTB r2,r1
  MOVI r1,#ATA_LBA2
  SHR r3,r10,16
  MOVI r2,255
  BOOL.8 r2,r3,r2
  OUTB r2,r1
  MOVI r1,#ATA_CMD
  MOVI r2,0x20
  OUTB r2,r1
  CALL @ata_wait_bsy
  CMP r1,r0
  JMP[EQ] @arg_fail
  CALL @ata_wait_drq
  CMP r1,r0
  JMP[EQ] @arg_fail
  MOVI r1,#ATA_DATA
  MOVI r12,64
arg_l:
  INW r3,r1
  INW r4,r1
  INW r5,r1
  INW r6,r1
  ; hash bytes: b0,b1 | b2,b3 | b4,b5 | b6,b7
  LD r2,r0,@hpos
  LA r1,#HASHBUF
  ADD r2,r1,r2
  MOVI r10,255
  BOOL.8 r1,r3,r10
  ST r1,r2,0
  SHR r1,r3,8
  BOOL.8 r1,r1,r10
  ST r1,r2,1
  BOOL.8 r1,r4,r10
  ST r1,r2,2
  SHR r1,r4,8
  BOOL.8 r1,r1,r10
  ST r1,r2,3
  BOOL.8 r1,r5,r10
  ST r1,r2,4
  SHR r1,r5,8
  BOOL.8 r1,r1,r10
  ST r1,r2,5
  BOOL.8 r1,r6,r10
  ST r1,r2,6
  SHR r1,r6,8
  BOOL.8 r1,r1,r10
  ST r1,r2,7
  LD r1,r0,@hpos
  ADDI r1,r1,8
  ST r1,r0,@hpos
  MOVI r1,#ATA_DATA
  ; far head = byte-swap of r3; class = ((h>>2)&2)|(h>>15)
  MOVI r2,255
  BOOL.8 r10,r3,r2
  SHL r10,r10,8
  SHR r3,r3,8
  BOOL.8 r3,r3,r2
  BOOL.14 r3,r10,r3
  SHR r10,r3,2
  MOVI r2,2
  BOOL.8 r10,r10,r2
  SHR r3,r3,15
  BOOL.14 r3,r10,r3
  ; near head class, shifted into bits 2..3
  SHR r10,r6,2
  BOOL.8 r10,r10,r2
  SHR r6,r6,15
  BOOL.14 r6,r10,r6
  SHL r6,r6,2
  BOOL.14 r3,r6,r3
  ; payload LE32
  SHL r5,r5,16
  BOOL.14 r4,r4,r5
  STW r4,r11,r3
  ADD r11,r11,r13
  SUB r12,r12,r13
  JMP[NE] @arg_l
  MOVI r1,1
  JMP @arg_out
arg_fail:
  MOVI r1,0
arg_out:
  LD r15,r0,@arg_ret
  RET
arg_ret:
.word 0
hpos:
.word 0
plen:
.word 0

puts:
  SHL r1,r1,2
puts_l:
  LDB r2,r1,0
  CMP r2,r0
  RET[EQ]
  PUTC r2
  ADDI r1,r1,1
  JMP @puts_l
s_pass:
.str "UNIBOOT PASS\n"
s_fail:
.str "UNIBOOT FAIL\n"

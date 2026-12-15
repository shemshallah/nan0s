; manifest.nas - NaN-native 4096-byte F16b manifest emitter.
;
; manifest_emit r1=fields r2=output (both one byte per word)
;
; Field layout:
;   0   4  BID (LE32 bytes)
;   4  32  boot digest
;   36 32  kernel digest
;   68 32  guest digest
;   100 4  guest size (LE32 bytes)
;   104 32 root
;   136 32 tag
;   168 16 key id
;   184 32 OTS public key
;   216 2144 signature
manifest_emit_bytes:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ADD r10,r1,r0
  ADD r11,r2,r0
  ; zero 4096
  ADD r1,r11,r0
  LA r2,4096
  CALL @mb_zero
  ; magic "NMAN", version 2
  MOVI r1,0x4D4E
  MOVHI r1,0x4E41
  ADD r2,r11,r0
  CALL @mb32
  MOVI r1,2
  ADD r2,r11,r0
  MOVI r3,4
  ADD r2,r2,r3
  CALL @mb32
  ; BID
  ADD r1,r10,r0
  ADD r2,r11,r0
  MOVI r3,8
  ADD r2,r2,r3
  MOVI r3,4
  CALL @mb_copy
  ; flags / counts / offsets
  MOVI r1,3
  ADD r2,r11,r0
  MOVI r3,0x0C
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,3
  ADD r2,r11,r0
  MOVI r3,0x10
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,0x40
  ADD r2,r11,r0
  MOVI r3,0x14
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,0x128
  ADD r2,r11,r0
  MOVI r3,0x18
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,0x148
  ADD r2,r11,r0
  MOVI r3,0x1C
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,1
  ADD r2,r11,r0
  MOVI r3,0x20
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,4
  ADD r2,r11,r0
  MOVI r3,0x24
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,67
  ADD r2,r11,r0
  MOVI r3,0x28
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,0x200
  ADD r2,r11,r0
  MOVI r3,0x2C
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,0x860
  ADD r2,r11,r0
  MOVI r3,0x30
  ADD r2,r2,r3
  CALL @mb32
  ; region 1: boot
  MOVI r1,1
  ADD r2,r11,r0
  MOVI r3,0x40
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,1
  ADD r2,r11,r0
  MOVI r3,0x44
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,0
  MOVI r2,0
  ADD r3,r11,r0
  MOVI r4,0x48
  ADD r3,r3,r4
  CALL @mb64
  MOVI r1,512
  MOVI r2,0
  ADD r3,r11,r0
  MOVI r4,0x50
  ADD r3,r3,r4
  CALL @mb64
  ADD r1,r10,r0
  MOVI r3,4
  ADD r1,r1,r3
  ADD r2,r11,r0
  MOVI r3,0x58
  ADD r2,r2,r3
  MOVI r3,32
  CALL @mb_copy
  ; region 2: kernel
  MOVI r1,2
  ADD r2,r11,r0
  MOVI r3,0x78
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,1
  ADD r2,r11,r0
  MOVI r3,0x7C
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,512
  MOVI r2,0
  ADD r3,r11,r0
  MOVI r4,0x80
  ADD r3,r3,r4
  CALL @mb64
  MOVI r1,60928
  MOVI r2,0
  ADD r3,r11,r0
  MOVI r4,0x88
  ADD r3,r3,r4
  CALL @mb64
  ADD r1,r10,r0
  MOVI r3,36
  ADD r1,r1,r3
  ADD r2,r11,r0
  MOVI r3,0x90
  ADD r2,r2,r3
  MOVI r3,32
  CALL @mb_copy
  ; region 3: guest
  MOVI r1,3
  ADD r2,r11,r0
  MOVI r3,0xB0
  ADD r2,r2,r3
  CALL @mb32
  MOVI r1,1
  ADD r2,r11,r0
  MOVI r3,0xB4
  ADD r2,r2,r3
  CALL @mb32
  LA r1,66048
  MOVI r2,0
  ADD r3,r11,r0
  MOVI r4,0xB8
  ADD r3,r3,r4
  CALL @mb64
  ; guest size: 64-bit, low 4 from fields
  ADD r1,r10,r0
  MOVI r3,100
  ADD r1,r1,r3
  ADD r2,r11,r0
  MOVI r3,0xC0
  ADD r2,r2,r3
  MOVI r3,4
  CALL @mb_copy
  ADD r1,r10,r0
  MOVI r3,68
  ADD r1,r1,r3
  ADD r2,r11,r0
  MOVI r3,0xC8
  ADD r2,r2,r3
  MOVI r3,32
  CALL @mb_copy
  ; key id, pubkey, root, tag
  ADD r1,r10,r0
  MOVI r3,168
  ADD r1,r1,r3
  ADD r2,r11,r0
  MOVI r3,0xE8
  ADD r2,r2,r3
  MOVI r3,16
  CALL @mb_copy
  ADD r1,r10,r0
  MOVI r3,184
  ADD r1,r1,r3
  ADD r2,r11,r0
  MOVI r3,0xF8
  ADD r2,r2,r3
  MOVI r3,32
  CALL @mb_copy
  ADD r1,r10,r0
  MOVI r3,104
  ADD r1,r1,r3
  ADD r2,r11,r0
  MOVI r3,0x128
  ADD r2,r2,r3
  MOVI r3,32
  CALL @mb_copy
  ADD r1,r10,r0
  MOVI r3,136
  ADD r1,r1,r3
  ADD r2,r11,r0
  MOVI r3,0x148
  ADD r2,r2,r3
  MOVI r3,32
  CALL @mb_copy
  ; signature
  ADD r1,r10,r0
  MOVI r3,216
  ADD r1,r1,r3
  ADD r2,r11,r0
  MOVI r3,0x200
  ADD r2,r2,r3
  MOVI r3,2144
  CALL @mb_copy
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; mb32 r1=value r2=dst
mb32:
  MOVI r3,255
  BOOL.8 r4,r1,r3
  STB r4,r2,0
  SHR r4,r1,8
  BOOL.8 r4,r4,r3
  STB r4,r2,1
  SHR r4,r1,16
  BOOL.8 r4,r4,r3
  STB r4,r2,2
  SHR r4,r1,24
  BOOL.8 r4,r4,r3
  STB r4,r2,3
  RET

; mb_zero r1=dst r2=count
mb_zero:
  MOVI r4,0
mfz_l:
  CMP r4,r2
  JMP[GE] @mfz_d
  ADD r5,r1,r4
  STB r0,r5,0
  ADD r4,r4,r13
  JMP @mfz_l
mfz_d:
  RET

; mb_copy r1=src r2=dst r3=len
mb_copy:
  MOVI r4,0
mfc_l:
  CMP r4,r3
  JMP[GE] @mfc_d
  ADD r5,r1,r4
  LD r5,r5,0
  ADD r6,r2,r4
  STB r5,r6,0
  ADD r4,r4,r13
  JMP @mfc_l
mfc_d:
  RET

; mb32 r1=value r2=dst
mb32:
  MOVI r3,255
  BOOL.8 r4,r1,r3
  STB r4,r2,0
  SHR r4,r1,8
  BOOL.8 r4,r4,r3
  STB r4,r2,1
  SHR r4,r1,16
  BOOL.8 r4,r4,r3
  STB r4,r2,2
  SHR r4,r1,24
  BOOL.8 r4,r4,r3
  STB r4,r2,3
  RET

; mb64 r1=lo r2=hi r3=dst
mb64:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ADD r9,r2,r0
  ADD r10,r3,r0
  ADD r2,r10,r0
  CALL @mb32
  MOVI r4,4
  ADD r2,r10,r4
  ADD r1,r9,r0
  CALL @mb32
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

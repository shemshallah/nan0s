; sha256.nas - NaN-native SHA-256 (byte values as one char per word).
;
; sha256 r1=data char array r2=length r3=digest char array (32)
; Uses fixed state in the LDS/STS bank; not reentrant.
.equ SHA_H    0xF0B00
.equ SHA_W    0xF0B08
.equ SHA_I    0xF0B48
.equ SHA_TOT  0xF0B49
.equ SHA_LEN  0xF0B4A
.equ SHA_DIG  0xF0B4B
.equ SHA_H0   0xF0B50
.equ SHA_TAIL 0xF0C00

sha256:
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
  ST r2,r0,#SHA_TOT
  ST r3,r0,#SHA_DIG
  ; init H
  LA r2,#SHA_H
  MOVI r1,0xE667
  MOVHI r1,0x6A09
  ST r1,r2,0
  MOVI r1,0xAE85
  MOVHI r1,0xBB67
  ST r1,r2,1
  MOVI r1,0xF372
  MOVHI r1,0x3C6E
  ST r1,r2,2
  MOVI r1,0xF53A
  MOVHI r1,0xA54F
  ST r1,r2,3
  MOVI r1,0x527F
  MOVHI r1,0x510E
  ST r1,r2,4
  MOVI r1,0x688C
  MOVHI r1,0x9B05
  ST r1,r2,5
  MOVI r1,0xD9AB
  MOVHI r1,0x1F83
  ST r1,r2,6
  MOVI r1,0xCD19
  MOVHI r1,0x5BE0
  ST r1,r2,7

  ; full blocks
sh_blocks:
  MOVI r1,64
  CMP r11,r1
  JMP[LT] @sh_tail
  ADD r1,r10,r0
  CALL @sha256_block
  MOVI r1,64
  ADD r10,r10,r1
  SUB r11,r11,r1
  JMP @sh_blocks

sh_tail:
  ST r11,r0,#SHA_LEN
  ; zero 128-byte tail
  LA r2,#SHA_TAIL
  MOVI r1,0
  MOVI r3,0
sh_zero:
  MOVI r4,128
  CMP r3,r4
  JMP[GE] @sh_copy
  ST r1,r2,0
  ADD r2,r2,r13
  ADD r3,r3,r13
  JMP @sh_zero
sh_copy:
  LA r2,#SHA_TAIL
  MOVI r3,0
  ADD r6,r10,r0
sh_cp:
  LD r1,r0,#SHA_LEN
  CMP r3,r1
  JMP[GE] @sh_pad
  ADD r4,r6,r3
  LD r4,r4,0
  ADD r5,r2,r3
  ST r4,r5,0
  ADD r3,r3,r13
  JMP @sh_cp
sh_pad:
  MOVI r4,128
  LA r5,#SHA_TAIL
  ADD r6,r5,r3
  ST r4,r6,0
  MOVI r4,56
  CMP r3,r4
  JMP[LT] @sh_one
  ; zero the second block, base = tail+64
  MOVI r4,64
  ADD r5,r5,r4
  MOVI r1,0
  MOVI r3,0
sh_z2:
  MOVI r4,64
  CMP r3,r4
  JMP[GE] @sh_two
  ST r1,r5,0
  ADD r5,r5,r13
  ADD r3,r3,r13
  JMP @sh_z2
sh_two:
  LA r5,#SHA_TAIL
  MOVI r4,64
  ADD r5,r5,r4
  ST r5,r0,#SHA_I
  JMP @sh_wlen
sh_one:
  LA r5,#SHA_TAIL
  ST r5,r0,#SHA_I
sh_wlen:
  LD r6,r0,#SHA_I
  MOVI r4,56
  ADD r6,r6,r4
  LD r1,r0,#SHA_TOT
  SHR r4,r1,29
  SHL r5,r1,3
  MOVI r7,255
  SHR r8,r4,24
  ST r8,r6,0
  SHR r8,r4,16
  BOOL.8 r8,r8,r7
  ST r8,r6,1
  SHR r8,r4,8
  BOOL.8 r8,r8,r7
  ST r8,r6,2
  BOOL.8 r8,r4,r7
  ST r8,r6,3
  SHR r8,r5,24
  ST r8,r6,4
  SHR r8,r5,16
  BOOL.8 r8,r8,r7
  ST r8,r6,5
  SHR r8,r5,8
  BOOL.8 r8,r8,r7
  ST r8,r6,6
  BOOL.8 r8,r5,r7
  ST r8,r6,7
  LA r1,#SHA_TAIL
  CALL @sha256_block
  LD r3,r0,#SHA_LEN
  MOVI r4,56
  CMP r3,r4
  JMP[LT] @sh_out
  LA r1,#SHA_TAIL
  MOVI r4,64
  ADD r1,r1,r4
  CALL @sha256_block
sh_out:
  ; digest big-endian
  LD r3,r0,#SHA_DIG
  LA r2,#SHA_H
  MOVI r4,0
sh_o1:
  MOVI r7,8
  CMP r4,r7
  JMP[GE] @sh_done
  ADD r5,r2,r4
  LD r5,r5,0
  MOVI r7,4
  MUL r6,r4,r7
  ADD r6,r3,r6
  SHR r8,r5,24
  ST r8,r6,0
  SHR r8,r5,16
  MOVI r7,255
  BOOL.8 r8,r8,r7
  ST r8,r6,1
  SHR r8,r5,8
  BOOL.8 r8,r8,r7
  ST r8,r6,2
  BOOL.8 r8,r5,r7
  ST r8,r6,3
  ADD r4,r4,r13
  JMP @sh_o1
sh_done:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- sha256_block r1=64 chars
sha256_block:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r10,r14,0
  ADD r14,r14,r13
  ST r11,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ADD r11,r1,r0
  ; save initial H
  LA r2,#SHA_H
  LA r3,#SHA_H0
  MOVI r10,0
sb_h0:
  MOVI r1,8
  CMP r10,r1
  JMP[GE] @sb_h0d
  ADD r4,r2,r10
  LD r5,r4,0
  ADD r4,r3,r10
  ST r5,r4,0
  ADD r10,r10,r13
  JMP @sb_h0
sb_h0d:
  ; W[0..15]
  MOVI r10,0
sb_w1:
  MOVI r1,16
  CMP r10,r1
  JMP[GE] @sb_exp
  MOVI r1,4
  MUL r1,r10,r1
  ADD r1,r11,r1
  LD r2,r1,0
  SHL r2,r2,24
  LD r3,r1,1
  SHL r3,r3,16
  BOOL.14 r2,r2,r3
  LD r3,r1,2
  SHL r3,r3,8
  BOOL.14 r2,r2,r3
  LD r3,r1,3
  BOOL.14 r2,r2,r3
  LA r3,#SHA_W
  ADD r3,r3,r10
  ST r2,r3,0
  ADD r10,r10,r13
  JMP @sb_w1
  ; W[16..63]
sb_exp:
  MOVI r10,16
sb_w2:
  MOVI r1,64
  CMP r10,r1
  JMP[GE] @sb_rounds
  ; s0 = ror7(W[i-15]) ^ ror18(W[i-15]) ^ (W[i-15]>>3)
  LA r1,#SHA_W
  MOVI r2,15
  SUB r2,r10,r2
  ADD r1,r1,r2
  LD r6,r1,0
  ADD r1,r6,r0
  CALL @sha_ror7
  ADD r4,r1,r0
  ADD r1,r6,r0
  CALL @sha_ror18
  BOOL.6 r4,r4,r1
  SHR r5,r6,3
  BOOL.6 r4,r4,r5
  ; s1 = ror17(W[i-2]) ^ ror19(W[i-2]) ^ (W[i-2]>>10)
  LA r1,#SHA_W
  MOVI r2,2
  SUB r2,r10,r2
  ADD r1,r1,r2
  LD r6,r1,0
  ADD r1,r6,r0
  CALL @sha_ror17
  ADD r5,r1,r0
  ADD r1,r6,r0
  CALL @sha_ror19
  BOOL.6 r5,r5,r1
  SHR r7,r6,10
  BOOL.6 r5,r5,r7
  ; W[i] = W[i-16]+s0+W[i-7]+s1
  LA r1,#SHA_W
  MOVI r2,16
  SUB r2,r10,r2
  ADD r1,r1,r2
  LD r1,r1,0
  ADD r1,r1,r4
  LA r2,#SHA_W
  MOVI r3,7
  SUB r3,r10,r3
  ADD r2,r2,r3
  LD r2,r2,0
  ADD r1,r1,r2
  ADD r1,r1,r5
  LA r2,#SHA_W
  ADD r2,r2,r10
  ST r1,r2,0
  ADD r10,r10,r13
  JMP @sb_w2

  ; rounds
sb_rounds:
  MOVI r10,0
sb_r:
  MOVI r1,64
  CMP r10,r1
  JMP[GE] @sb_add
  LA r1,#SHA_H
  ; S1 = ror6(e)^ror11(e)^ror25(e), e=H[4]
  LD r6,r1,4
  ADD r1,r6,r0
  CALL @sha_ror6
  ADD r4,r1,r0
  ADD r1,r6,r0
  CALL @sha_ror11
  BOOL.6 r4,r4,r1
  ADD r1,r6,r0
  CALL @sha_ror25
  BOOL.6 r4,r4,r1
  ; ch = (e&f) ^ (~e&g)
  LA r1,#SHA_H
  LD r2,r1,5
  BOOL.8 r5,r6,r2
  LD r2,r1,6
  BOOL.2 r2,r6,r2
  BOOL.6 r5,r5,r2
  ; temp1 = h + S1 + ch + K[i] + W[i]
  LD r6,r1,7
  ADD r6,r6,r4
  ADD r6,r6,r5
  LA r2,@sha_k
  ADD r2,r2,r10
  LD r2,r2,0
  ADD r6,r6,r2
  LA r2,#SHA_W
  ADD r2,r2,r10
  LD r2,r2,0
  ADD r6,r6,r2
  ; S0 = ror2(a)^ror13(a)^ror22(a)
  LA r1,#SHA_H
  LD r7,r1,0
  ADD r1,r7,r0
  CALL @sha_ror2
  ADD r4,r1,r0
  ADD r1,r7,r0
  CALL @sha_ror13
  BOOL.6 r4,r4,r1
  ADD r1,r7,r0
  CALL @sha_ror22
  BOOL.6 r4,r4,r1
  ; maj = (a&b) | (c & (a|b))
  LA r1,#SHA_H
  LD r2,r1,1
  BOOL.8 r5,r7,r2
  BOOL.14 r2,r7,r2
  LD r3,r1,2
  BOOL.8 r2,r2,r3
  BOOL.14 r5,r5,r2
  ADD r5,r4,r5          ; temp2
  ; update H
  LA r1,#SHA_H
  LD r2,r1,6
  ST r2,r1,7
  LD r2,r1,5
  ST r2,r1,6
  LD r2,r1,4
  ST r2,r1,5
  LD r2,r1,3
  ADD r2,r2,r6
  ST r2,r1,4
  LD r2,r1,2
  ST r2,r1,3
  LD r2,r1,1
  ST r2,r1,2
  LD r2,r1,0
  ST r2,r1,1
  ADD r2,r6,r5
  ST r2,r1,0
  ADD r10,r10,r13
  JMP @sb_r
sb_add:
  ; H[k] += H0[k]
  LA r1,#SHA_H0
  LA r2,#SHA_H
  MOVI r10,0
sb_a:
  MOVI r3,8
  CMP r10,r3
  JMP[GE] @sb_done
  ADD r3,r2,r10
  LD r4,r3,0
  ADD r5,r1,r10
  LD r5,r5,0
  ADD r4,r4,r5
  ST r4,r3,0
  ADD r10,r10,r13
  JMP @sb_a
sb_done:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r11,r14,0
  SUB r14,r14,r13
  LD r10,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---- rotations (immediate)
sha_ror2:
  SHR r2,r1,2
  SHL r3,r1,30
  BOOL.14 r1,r2,r3
  RET
sha_ror6:
  SHR r2,r1,6
  SHL r3,r1,26
  BOOL.14 r1,r2,r3
  RET
sha_ror7:
  SHR r2,r1,7
  SHL r3,r1,25
  BOOL.14 r1,r2,r3
  RET
sha_ror11:
  SHR r2,r1,11
  SHL r3,r1,21
  BOOL.14 r1,r2,r3
  RET
sha_ror13:
  SHR r2,r1,13
  SHL r3,r1,19
  BOOL.14 r1,r2,r3
  RET
sha_ror17:
  SHR r2,r1,17
  SHL r3,r1,15
  BOOL.14 r1,r2,r3
  RET
sha_ror18:
  SHR r2,r1,18
  SHL r3,r1,14
  BOOL.14 r1,r2,r3
  RET
sha_ror19:
  SHR r2,r1,19
  SHL r3,r1,13
  BOOL.14 r1,r2,r3
  RET
sha_ror22:
  SHR r2,r1,22
  SHL r3,r1,10
  BOOL.14 r1,r2,r3
  RET
sha_ror25:
  SHR r2,r1,25
  SHL r3,r1,7
  BOOL.14 r1,r2,r3
  RET

sha_k:
 .word 0x428A2F98,0x71374491,0xB5C0FBCF,0xE9B5DBA5,0x3956C25B,0x59F111F1,0x923F82A4,0xAB1C5ED5
 .word 0xD807AA98,0x12835B01,0x243185BE,0x550C7DC3,0x72BE5D74,0x80DEB1FE,0x9BDC06A7,0xC19BF174
 .word 0xE49B69C1,0xEFBE4786,0x0FC19DC6,0x240CA1CC,0x2DE92C6F,0x4A7484AA,0x5CB0A9DC,0x76F988DA
 .word 0x983E5152,0xA831C66D,0xB00327C8,0xBF597FC7,0xC6E00BF3,0xD5A79147,0x06CA6351,0x14292967
 .word 0x27B70A85,0x2E1B2138,0x4D2C6DFC,0x53380D13,0x650A7354,0x766A0ABB,0x81C2C92E,0x92722C85
 .word 0xA2BFE8A1,0xA81A664B,0xC24B8B70,0xC76C51A3,0xD192E819,0xD6990624,0xF40E3585,0x106AA070
 .word 0x19A4C116,0x1E376C08,0x2748774C,0x34B0BCB5,0x391C0CB3,0x4ED8AA4A,0x5B9CCA4F,0x682E6FF3
 .word 0x748F82EE,0x78A5636F,0x84C87814,0x8CC70208,0x90BEFFFA,0xA4506CEB,0xBEF9A3F7,0xC67178F2

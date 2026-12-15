; a64_ntok_vocab_test.nas - vocab string -> id hash lookup.
.org 0
JMP @main
.org 0x10000
.include "../lib/nmod_smol.nas"
main:
  MOVI r13,1
  MOVI r0,0
  MOVI r14,0x7000
  CALL @nobj_init
  CALL @smol_parse
  CMP r1,r0
  JMP[NE] @fail
  CALL @smol_tok_init
  CMP r1,r0
  JMP[NE] @fail
  CALL @ntok_vocab_init
  CMP r1,r0
  JMP[NE] @fail
  CALL @ntok_merge_init
  CMP r1,r0
  JMP[EQ] @mok
  LD r1,r0,#NT_RANK
  CALL @phex
  JMP @fail
mok:
  CALL @ntok_byte_init
  CMP r1,r0
  JMP[NE] @fail
  LA r1,#SMOL_BYTEID
  LD r1,r1,0x68
  CALL @phex
  LA r1,#SMOL_BYTEID
  LD r1,r1,0x65
  CALL @phex
  LA r1,#SMOL_BYTEID
  LD r1,r1,0x6C
  CALL @phex
  LA r1,#SMOL_BYTEID
  LD r1,r1,0x6F
  CALL @phex
  MOVI r1,10
  PUTC r1
  MOVI r1,88
  MOVI r2,85
  CALL @ntok_merge_lookup
  CALL @phex
  MOVI r1,92
  MOVI r2,92
  CALL @ntok_merge_lookup
  CALL @phex
  MOVI r1,255
  MOVI r2,92
  CALL @ntok_merge_lookup
  CALL @phex
  MOVI r1,255
  MOVI r2,764
  CALL @ntok_merge_lookup
  CALL @phex
  MOVI r1,764
  MOVI r2,95
  CALL @ntok_merge_lookup
  CALL @phex
  MOVI r1,10
  PUTC r1
  LA r6,@bpeq
  MOVI r7,5
bploop:
  CMP r7,r0
  JMP[EQ] @bdone
  ST r6,r0,#SMOL_SCR+40
  ST r7,r0,#SMOL_SCR+41
  LD r1,r6,0
  MOVI r2,0
  LD r3,r6,1
  LA r4,@bpeout
  CALL @ntok_bpe
  ST r1,r0,#SMOL_SCR+42
  CALL @phex
  LD r6,r0,#SMOL_SCR+40
  LD r7,r0,#SMOL_SCR+41
  LD r2,r0,#SMOL_SCR+42
  CMP r2,r0
  JMP[LE] @bnext
  LA r8,@bpeout
  MOVI r9,0
bpid:
  LD r1,r8,0
  CALL @phex
  ADD r8,r8,r13
  ADD r9,r9,r13
  CMP r9,r2
  JMP[NE] @bpid
bnext:
  ADD r6,r6,r13
  ADD r6,r6,r13
  SUB r7,r7,r13
  JMP @bploop
bdone:
  LA r1,@e_comma_world
  MOVI r2,0
  MOVI r3,7
  CALL @ntok_pt_match
  CALL @phex
  LA r1,@e_comma_world
  MOVI r2,1
  MOVI r3,7
  CALL @ntok_pt_match
  CALL @phex
  MOVI r1,10
  PUTC r1
  LA r6,@encq
  MOVI r7,6
enloop:
  CMP r7,r0
  JMP[EQ] @endone
  ST r6,r0,#SMOL_SCR+40
  ST r7,r0,#SMOL_SCR+41
  LD r1,r6,0
  LD r2,r6,1
  LA r3,@bpeout
  CALL @ntok_encode
  ST r1,r0,#SMOL_SCR+42
  CALL @phex
  LD r6,r0,#SMOL_SCR+40
  LD r7,r0,#SMOL_SCR+41
  LD r2,r0,#SMOL_SCR+42
  CMP r2,r0
  JMP[LE] @ennext
  LA r8,@bpeout
  MOVI r9,0
enid:
  LD r1,r8,0
  CALL @phex
  ADD r8,r8,r13
  ADD r9,r9,r13
  CMP r9,r2
  JMP[NE] @enid
ennext:
  ADD r6,r6,r13
  ADD r6,r6,r13
  SUB r7,r7,r13
  JMP @enloop
endone:
  MOVI r1,10
  PUTC r1
  HALT
bdone2:
  MOVI r1,10
  PUTC r1
  HALT
  LA r6,@queries
  MOVI r7,4
qloop:
  CMP r7,r0
  JMP[EQ] @mtest
  ST r6,r0,#SMOL_SCR+40
  ST r7,r0,#SMOL_SCR+41
  LD r1,r6,0
  LD r2,r6,1
  CALL @ntok_vocab_lookup_guest
  CALL @phex
  LD r6,r0,#SMOL_SCR+40
  LD r7,r0,#SMOL_SCR+41
  ADD r6,r6,r13
  ADD r6,r6,r13
  SUB r7,r7,r13
  JMP @qloop
mtest:
  MOVI r1,88
  MOVI r2,85
  CALL @ntok_merge_lookup
  CALL @phex
  MOVI r1,216
  MOVI r2,100
  CALL @ntok_merge_lookup
  CALL @phex
  MOVI r1,999
  MOVI r2,999
  CALL @ntok_merge_lookup
  CALL @phex
done:
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT
phex:
  ST r15,r14,0
  ADD r14,r14,r13
  MOVI r5,8
ph_l:
  SHR r4,r1,28
  MOVI r3,10
  CMP r4,r3
  JMP[LT] @ph_d
  ADDI r4,r4,55
  JMP @ph_p
ph_d:
  ADDI r4,r4,48
ph_p:
  PUTC r4
  SHL r1,r1,4
  SUB r5,r5,r13
  CMP r5,r0
  JMP[NE] @ph_l
  MOVI r4,32
  PUTC r4
  SUB r14,r14,r13
  LD r15,r14,0
  RET
queries:
 .word @q_hello,5
 .word @q_comma,1
 .word @q_world,5
 .word @q_imstart,12
q_hello:
 .word 0x6C6C6568,0x0000006F
q_comma:
 .word 0x0000002C
q_world:
 .word 0x6C726F77,0x00000064
q_imstart:
 .word 0x6D697C3C,0x6174735F,0x3E7C7472
bpeq:
 .word @b_hello,5
 .word @b_world,5
 .word @b_the,4
 .word @b_Hello,5
 .word @b_comma,1
b_hello:
 .word 0x6C6C6568,0x0000006F
b_world:
 .word 0x6C726F77,0x00000064
b_the:
 .word 0x65687420
b_Hello:
 .word 0x6C6C6548,0x0000006F
b_comma:
 .word 0x0000002C
bpeout:
 .word 0,0,0,0,0,0,0,0
encq:
 .word @e_hello_world,11
 .word @e_hello_comma,13
 .word @e_world,6
 .word @e_comma_world,7
 .word @e_cafe,5
 .word @e_nihao,6
e_hello_world:
 .word 0x6C6C6568,0x6F77206F,0x00646C72
e_hello_comma:
 .word 0x6C6C6548,0x77202C6F,0x646C726F,0x00000021
e_world:
 .word 0x726F7720,0x0000646C
e_comma_world:
 .word 0x6F77202C,0x00646C72
e_cafe:
 .word 0xC3666163,0x000000A9
e_nihao:
 .word 0xE5A0BDE4,0x0000BDA5

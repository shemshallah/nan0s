; a64_smol_prepare_test.nas - GGUF parse + 272-tensor conversion on the A64 core.
; The GGUF is preloaded in guest-word payload form by the dev transport:
;   python3 tools/mk_smol_stage.py GGUF tmp/smol/stage.img
;   set -a; . tools/a64_smol_env.sh; set +a   # relocated 512 MiB layout
;   A64_MEM=512M A64_LOAD="tmp/smol/stage.img,0x49000000" ...
; On QEMU the interpreted 272-tensor conversion exceeds 6.5 minutes; this
; image is the slow reference path.  The native arena path is the fast one.
.org 0
JMP @main
.org 0x2000
.include "../lib/nmod_smol.nas"
main:
  MOVI r13,1
  MOVI r14,0x7000
  CALL @nobj_init
  CALL @smol_prepare
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,80
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT

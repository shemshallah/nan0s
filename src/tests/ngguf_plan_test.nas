; ngguf_plan_test.nas - mixed-type per-tensor dispatch table.
;
; Proves ngguf_tensor_plan returns the Q4_0/Q4_1/Q5_0/Q5_1/Q8_0/F32/F16/BF16
; family, converted words/block and source bytes/block, and rejects bad magic
; or an unknown dtype.  Prints O on success, F on failure.

.org 0
JMP @main

.org 0x9000
r_f32:
  .word 0x4554474E,0
r_f16:
  .word 0x4554474E,1
r_q40:
  .word 0x4554474E,2
r_q41:
  .word 0x4554474E,3
r_q50:
  .word 0x4554474E,6
r_q51:
  .word 0x4554474E,7
r_q80:
  .word 0x4554474E,8
r_q4k:
  .word 0x4554474E,12
r_q6k:
  .word 0x4554474E,14
r_bf16:
  .word 0x4554474E,30
r_bad:
  .word 0x4554474E,4
r_magic:
  .word 0,2

.org 0x10000
.include "../lib/nq4.nas"
.include "../lib/ngguf.nas"

main:
  MOVI r0,0
  MOVI r13,1
  MOVI r14,0x7000

  LA r1,@r_f32
  MOVI r2,6
  MOVI r3,0
  MOVI r4,4
  CALL @check
  LA r1,@r_f16
  MOVI r2,7
  MOVI r3,0
  MOVI r4,2
  CALL @check
  LA r1,@r_q40
  MOVI r2,1
  MOVI r3,5
  MOVI r4,18
  CALL @check
  LA r1,@r_q41
  MOVI r2,2
  MOVI r3,6
  MOVI r4,20
  CALL @check
  LA r1,@r_q50
  MOVI r2,3
  MOVI r3,6
  MOVI r4,22
  CALL @check
  LA r1,@r_q51
  MOVI r2,4
  MOVI r3,7
  MOVI r4,24
  CALL @check
  LA r1,@r_q80
  MOVI r2,5
  MOVI r3,9
  MOVI r4,34
  CALL @check
  LA r1,@r_q4k
  MOVI r2,9
  MOVI r3,36
  MOVI r4,144
  CALL @check
  LA r1,@r_q6k
  MOVI r2,10
  MOVI r3,53
  MOVI r4,210
  CALL @check
  LA r1,@r_bf16
  MOVI r2,8
  MOVI r3,0
  MOVI r4,2
  CALL @check

  LA r1,@r_bad
  CALL @ngguf_tensor_plan
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@r_magic
  CALL @ngguf_tensor_plan
  CMP r1,r0
  JMP[NE] @fail

  MOVI r1,79
  PUTC r1
  HALT

; r1=record r2=family r3=dest words r4=source bytes
check:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r2,r0,0x9500
  ST r3,r0,0x9501
  ST r4,r0,0x9502
  CALL @ngguf_tensor_plan
  LD r5,r0,0x9500
  CMP r1,r5
  JMP[NE] @fail
  LD r5,r0,0x9501
  CMP r2,r5
  JMP[NE] @fail
  LD r5,r0,0x9502
  CMP r3,r5
  JMP[NE] @fail
  SUB r14,r14,r13
  LD r15,r14,0
  RET

fail:
  MOVI r1,70
  PUTC r1
  HALT

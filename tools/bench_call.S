.text
.global bench_call
.type bench_call,%function
// bench_call(code x0, x19 base x1, regs x2)
bench_call:
  stp x29,x30,[sp,#-16]!
  stp x18,x19,[sp,#-16]!
  stp x20,x21,[sp,#-16]!
  stp q8,q9,[sp,#-32]!
  stp q10,q11,[sp,#-32]!
  stp q12,q13,[sp,#-32]!
  stp q14,q15,[sp,#-32]!
  mov x19,x1
  mov x21,x2
  blr x0
  ldp q14,q15,[sp],#32
  ldp q12,q13,[sp],#32
  ldp q10,q11,[sp],#32
  ldp q8,q9,[sp],#32
  ldp x20,x21,[sp],#16
  ldp x18,x19,[sp],#16
  ldp x29,x30,[sp],#16
  ret
.size bench_call,.-bench_call

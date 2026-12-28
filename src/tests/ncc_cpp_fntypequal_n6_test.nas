.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,@c_src
CALL @ncc_compile
CALL @ncc_run
HALT
c_src:
.str "extern \"C\" int printf(const char*,...);\ntypedef int N(int) noexcept; typedef int P(int);\nint f(int x){ return x; }\nint main(){ P* p=&f; N* q=static_cast<N*>(p); return q(1); }"

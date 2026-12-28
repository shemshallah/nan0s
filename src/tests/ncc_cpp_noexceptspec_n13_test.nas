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
.str "extern \"C\" int printf(const char*,...);\ntypedef int F() noexcept(1);\ntypedef int G() noexcept(2-2);\nint f() noexcept { return 1; }\nint g(){ return 2; }\nint main(){ F* p = &g; G* q = &f; return 0; }\n"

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
.str "extern \"C\" int printf(const char*,...);\ntypedef int Fn(int);\nstruct C { int m(Fn f){return f(1);} };\nint main(){ int (C::*p)(int) = &C::m; return 0; }\n"

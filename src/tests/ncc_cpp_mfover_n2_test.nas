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
.str "extern \"C\" int printf(const char*,...);\nclass C { public: static int s_add(int a){ return a; } };\nint main(){ int (C::*p)(int) = &C::s_add; return 0; }\n"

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
.str "extern \"C\" int printf(const char*,...);\ntypedef int N(int) noexcept(1);\nint h(int x){ return x; }\nint main(){ N* p = &h; return 0; }\n"

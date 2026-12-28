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
.str "extern \"C\" int printf(const char*,...);\nint f(int g(int), int x){return g(x);}\nint main(){ int (*p)(int, int) = &f; return 0; }\n"

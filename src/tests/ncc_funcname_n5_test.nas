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
.str "extern \"C\" int printf(const char*,...);\nstruct C { int m(){ int i = 0; __func__[i] = 'x'; return 0; } };\nint main(){ C c; return c.m(); }\n"

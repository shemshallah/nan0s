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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int x; }; struct D : B { int y; };\nint main(){ int D::*p = &D::y; int B::*q = p; return 0; }\n"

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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int f(int a){return a;} }; struct D : B { int g(int a){return a;} };\nint main(){ int (D::*p)(int) = &D::g; int (B::*q)(int) = p; return 0; }\n"

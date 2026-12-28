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
.str "extern \"C\" int printf(const char*,...);\nstruct B { protected: int f(){ return 1; } };\nstruct D : B { protected: using B::f; };\nint main(){ D d; int (D::*p)() = &D::f; return 0; }\n"

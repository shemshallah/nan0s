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
.str "extern \"C\" int printf(const char*,...);\nstruct C { int m(){return 1;} };\nstruct D { int m(){return 2;} };\nint main(){ C c; int (C::*p)()=&C::m, (D::*q)()=&C::m; return 0; }\n"

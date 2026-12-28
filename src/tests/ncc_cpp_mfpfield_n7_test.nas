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
.str "extern \"C\" int printf(const char*,...);\nstruct C { int f(int x) & {return x;} };\nstruct S { int (C::*mp)(int) &; };\nint main(){ C c; S s; s.mp = &C::f; return (static_cast<C&&>(c).*s.mp)(1); }\n"

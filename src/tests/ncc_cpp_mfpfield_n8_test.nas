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
.str "extern \"C\" int printf(const char*,...);\nstruct C { int h(int **a){return 0;} };\nstruct S { int (C::*ma)(int a[4]); };\nint main(){ S s; s.ma = &C::h; return 0; }\n"

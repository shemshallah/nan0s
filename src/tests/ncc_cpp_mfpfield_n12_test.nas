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
.str "extern \"C\" int printf(const char*,...);\nint v = 1;\nstruct C { int f(int x) const {return x;} };\nstruct S { int (C::*mp)(int) const noexcept(v); };\nint main(){ return 0; }\n"

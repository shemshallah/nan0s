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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nstruct C { int x; int (*m(int i))[3] { return &g[i]; } int (*cm(int i) const)[3] { return &g[i]; } };\nstruct D { int (*m(int i))[3] { return &g[i]; } };\nint main(){ int (*(C::*p)(int))[3]=&C::m; int (*(C::*cp)(int) const)[3]=static_cast<int (*(C::*)(int))[2]>(&C::cm); return 0; }\n"

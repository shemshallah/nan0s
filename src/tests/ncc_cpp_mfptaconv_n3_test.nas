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
.str "extern \"C\" int printf(const char*,...);\nint g[2][3]; struct C { int (*m(int i))[3]{return &g[i];} };\nint (*(C::*mp)(int))[3] = &C::m;\nint (*(C::**p)(int) const)[3] = &mp;\nint main(){return 0;}\n"

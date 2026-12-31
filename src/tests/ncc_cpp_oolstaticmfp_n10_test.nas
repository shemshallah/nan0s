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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nstruct C { int x; int (*m(int i))[3]{return &g[i];} int (*cm(int i) const)[3]{return &g[i];} };\nstruct D { int x; int (*m(int i))[3]{return &g[i];} };\nstruct S { static int (*(C::*pm)(int))[3]; };\nint (*(C::* const S::cpm)(int))[3] = &C::m;\nint main(){return 0;}\n"

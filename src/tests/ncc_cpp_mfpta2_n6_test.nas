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
.str "extern \"C\" int printf(const char*,...);\nint g[2][3];\nstruct C { int (*m(int i))[3] { return &g[i]; } };\nint (*(C::*mp)(int))[3] = &C::m;\nint (*(C::* const cmp)(int))[3] = &C::m;\nstruct S { int (*(C::**p)(int))[3]; int (*(C::* const *cp)(int))[3]; };\nint main(){ auto q = static_cast<int (*(C::**)(int))[3]>(&cmp); return 0; }\n"

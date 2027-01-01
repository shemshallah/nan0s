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
.str "extern \"C\" int printf(const char*,...);\nint g[2][3];\nint gx = 7;\nint gy = 8;\nconst int cg = 9;\nint pf(){ return 3; }\nvolatile int vf(){ return 4; }\nstruct C { int (*m(int i))[3] { return &g[i]; } int fm(){ return 5; } int pm(){ return 6; } volatile int vm(){ return 7; } };\nstruct D { int (*m(int i))[3] { return &g[i]; } };\nint (*(C::*mp)(int))[3] = &C::m;\nint (*(C::* const cmp)(int))[3] = &C::m;\nint (*(D::*dmp)(int))[3] = &D::m;\nstruct F { int (*(C::**q)(int) const)[3] = &mp; };\nint main(){return 0;}\n"

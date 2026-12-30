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
.str "extern \"C\" int printf(const char*,...);\nconst int ci = 1;\nstruct C { const int *m(int x){ return &ci; } };\nstruct S { static const int *(C::*mf)(int); };\nint *(C::*S::mf)(int) = 0;\nint main(){ return 0; }\n"

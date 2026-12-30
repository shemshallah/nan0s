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
.str "extern \"C\" int printf(const char*,...);\nint gm[2][3]={{7,8,9},{10,11,12}};\nstruct C { static const int (*m())[3]; };\nint (*C::m())[3] { return gm; }\nint main(){ return 0; }\n"

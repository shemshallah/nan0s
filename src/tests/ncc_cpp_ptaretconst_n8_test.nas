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
.str "extern \"C\" int printf(const char*,...);\nconst int gc[2][3]={{1,2,3},{4,5,6}};\nstruct C { int (*m())[3]; };\nconst int (*C::m())[3] { return gc; }\nint main(){ return 0; }\n"

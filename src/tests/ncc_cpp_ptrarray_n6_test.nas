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
.str "struct C { int m(int (*)[3]); };\nint (C::*mp)(int (*)[4]) = &C::m;\nint main() { return 0; }\n"

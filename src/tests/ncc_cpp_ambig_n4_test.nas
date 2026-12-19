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
.str "struct C { C(int x){} C(long long x){} };\nint main(){ C c(3.5); return 0; }\n"

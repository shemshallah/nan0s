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
.str "struct B { virtual int f(){ return 1; } };\nint main(){ B b; return b[0]; }\n"

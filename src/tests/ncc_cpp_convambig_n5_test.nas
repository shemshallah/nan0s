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
.str "struct C { explicit operator double(){ return 1.5; } explicit operator long long(){ return 2; } };\nint main(){ C c; int x = (int)c; return x; }\n"

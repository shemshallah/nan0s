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
.str "struct C { int a; long long b; C():a(1),b(2){} operator int&(){ return a; } operator long long&(){ return b; } };\nint main(){ C c; double d = c; return (int)d; }\n"

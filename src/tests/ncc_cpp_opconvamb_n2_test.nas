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
.str "struct S { int v; S():v(3){} operator int(){ return v; } operator int&(){ return v; } };\nint main(){ S s; return s + 1; }\n"

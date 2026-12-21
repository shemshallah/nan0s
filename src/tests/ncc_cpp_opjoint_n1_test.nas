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
.str "struct T { int v; T():v(0){} int operator+(int y){ return v + y; } };\nint operator+(T& t, int y){ return t.v + y; }\nint main(){ T t; int z = t + 1; return z; }\n"

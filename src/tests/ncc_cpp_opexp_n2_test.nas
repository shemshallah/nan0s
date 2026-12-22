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
.str "struct A { int b; A(int x):b(x){} private: int operator()(int x){ return b+x; } };\nint main(){ A a(10); return a.operator()(2); }\n"

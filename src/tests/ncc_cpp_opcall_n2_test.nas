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
.str "struct A { int x; A():x(1){} private: int operator()(int y){ return x+y; } };\nint main(){ A a; return a(2); }\n"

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
.str "class C { private: int f(); }; int C::f(){ return 9; } int main(){ C c; return c.f(); }"

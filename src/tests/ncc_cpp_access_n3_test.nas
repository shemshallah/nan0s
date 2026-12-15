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
.str "class C { public: int a; private: int b; }; class D { public: int f(C* p){ return p->b; } }; int main(){ return 0; }"

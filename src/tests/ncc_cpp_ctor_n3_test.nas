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
.str "class C { private: C(int a){ } public: int x; }; int main(){ C* p = new C(1); return 0; }"

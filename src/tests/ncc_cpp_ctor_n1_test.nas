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
.str "class C { private: int x; C(){ x=1; } public: int get(){ return x; } }; int main(){ C c; return 0; }"

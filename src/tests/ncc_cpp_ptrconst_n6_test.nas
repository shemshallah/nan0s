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
.str "extern \"C\" int printf(const char*,...);\nstruct A{int f() const{return 1;} private: int s() const{return 2;}}; int main(){A a; const A* p=&a; return p->s();}"

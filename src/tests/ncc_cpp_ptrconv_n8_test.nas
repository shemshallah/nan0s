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
.str "extern \"C\" int printf(const char*,...);\nstruct P{int *p; P(int *q):p(q){} explicit operator int*(){return p;} operator int(){return 1;}}; int main(){int a[2]={1,2}; P p(a); return p[1]; }"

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
.str "extern \"C\" int printf(const char*,...);\nstruct A{int a; A():a(1){}}; struct B{int b; B():b(2){}}; struct D:A,B{D():A(),B(){}}; struct W{int operator+(A a){return a.a;} int operator+(B b){return b.b;}}; int main(){W w; D d; return w+d;}"

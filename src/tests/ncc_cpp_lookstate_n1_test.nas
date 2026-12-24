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
.str "extern \"C\" int printf(const char*,...);\nstruct B{int b; B(int v):b(v){}}; struct R{int r; R(int v):r(v){}}; struct W{W(int q):w(q){} int w; int operator+(B b){return w+b.b;} int operator+(int x){return w+x;}}; int main(){W w(1); R r(2); return w+r;}"

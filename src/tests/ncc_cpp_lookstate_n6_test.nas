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
.str "extern \"C\" int printf(const char*,...);\nstruct B{int b; B():b(2){}}; struct D:private B{D():B(){}}; struct W{int operator+(B b){return b.b;} int operator+(int x){return x;}}; int main(){W w; D d; return w+d;}"

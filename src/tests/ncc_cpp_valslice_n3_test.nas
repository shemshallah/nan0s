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
.str "extern \"C\" int printf(const char*,...);\nstruct X{int a; X():a(1){}}; struct B{int b; B():b(2){}}; struct D:private B{D():B(){}}; struct V{V(){}}; int operator+(V v,B b){return b.b;} int main(){V v; D d; return v+d;}"

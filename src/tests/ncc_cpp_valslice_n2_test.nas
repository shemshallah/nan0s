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
.str "extern \"C\" int printf(const char*,...);\nstruct X{int a; X():a(1){}}; struct B{int b; B():b(2){}}; struct D:private B{D():B(){}}; struct M{int take(B b){return b.b;}}; int main(){D d; M m; return m.take(d);}"

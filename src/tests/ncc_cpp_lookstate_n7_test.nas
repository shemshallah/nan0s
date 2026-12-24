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
.str "extern \"C\" int printf(const char*,...);\nstruct B{int b; B():b(2){}}; struct D:private B{D():B(){}}; struct C{int c; C(B b):c(b.b){} C(int x):c(x){}}; int main(){D d; C c(d); return c.c;}"

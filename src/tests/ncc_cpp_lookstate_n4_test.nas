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
.str "extern \"C\" int printf(const char*,...);\nstruct A{int a; A():a(1){}}; struct B{int b; B():b(2){}}; struct D:A,B{D():A(),B(){}}; struct C{int c; C(A a):c(a.a){} C(B b):c(b.b){}}; int main(){D d; C c(d); return c.c;}"

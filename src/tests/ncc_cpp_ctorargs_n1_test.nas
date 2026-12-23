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
.str "extern \"C\" int printf(const char*,...);\nstruct A{int x; A(int v):x(v){}}; struct C{int v; C(int x):v(x){}}; int main(){ A a(7); C c(a); return c.v; }"

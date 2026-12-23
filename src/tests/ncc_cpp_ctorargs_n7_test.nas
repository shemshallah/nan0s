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
.str "extern \"C\" int printf(const char*,...);\nstruct B{int v; B(int x):v(x+10){}}; struct A{int x; A(int v):x(v){} explicit operator B() const { return B(x); }}; struct C{int v; C(B b):v(b.v){}}; int main(){ A a(7); C c(a); return c.v; }"

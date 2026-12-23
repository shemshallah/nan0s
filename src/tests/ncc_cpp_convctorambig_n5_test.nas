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
.str "extern \"C\" int printf(const char*,...);\nstruct C;\nstruct A { int x; A(int v):x(v){} operator C() const; };\nstruct C { int v; C():v(0){} C(const A& a):v(a.x+10){} };\nA::operator C() const { C r; r.v = x + 50; return r; }\nstruct H { int v; H(const C& c):v(c.v){} }; int main(){ A a(7); H h(a); return h.v; }\n"

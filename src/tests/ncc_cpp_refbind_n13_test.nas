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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int v; C():v(0){} }; struct A{ operator C() const { C x; return x; } }; void f(C& c){} int main(){ A a; f(a); return 0; }\n"

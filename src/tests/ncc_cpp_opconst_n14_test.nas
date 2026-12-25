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
.str "extern \"C\" int printf(const char*,...);\nstruct Proxy{int v; Proxy(int a):v(a){}}; struct A{Proxy p; A(int a):p(a){} Proxy* operator->(){return &p;} const Proxy* operator->() const {return &p;}}; int main(){const A a(7); a->v=5; return 0;}"

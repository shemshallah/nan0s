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
.str "extern \"C\" int printf(const char*,...);\nstruct B{int x; B(int v):x(v){}}; struct D: private B { int y; D(int a,int b):B(a),y(b){} }; struct C{int v; C(B b):v(b.x){}}; int main(){ D d(7,9); C c(d); return c.v; }"

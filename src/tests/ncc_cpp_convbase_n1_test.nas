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
.str "struct B { int v; B(int a):v(a){} };\nstruct D : private B { D(int a):B(a+10){} };\nstruct A { int a; D d; A(int x):a(x),d(x){} operator D&(){ return d; } };\nint take(const B& b){ return 1000 + b.v; }\nint main(){ A a(3); return take(a); }\n"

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
.str "struct B { int v; B(int a):v(a){} };\nstruct D1 : B { D1(int a):B(a+10){} };\nstruct D2 : B { D2(int a):B(a+20){} };\nstruct A { D1 d1; D2 d2; A():d1(1),d2(2){} operator D1&(){ return d1; } operator D2&(){ return d2; } };\nint take(const B& b){ return 1000 + b.v; }\nint main(){ A a; return take(a); }\n"

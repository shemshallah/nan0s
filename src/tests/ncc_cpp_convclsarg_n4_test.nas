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
.str "struct A { int x; A(int v):x(v){} };\nstruct C { int v; C(const A& a):v(a.x+10){} };\nvoid take(const C& c){}\nint main(){ take(7); return 0; }\n"

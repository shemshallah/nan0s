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
.str "struct V { int x; V(int a):x(a){} };\nstruct PD : private V { PD(int a):V(a){} };\nint operator&&(int a, const V& b){ return a + b.x; }\nint main(){ PD p(1); return 2 && p; }\n"

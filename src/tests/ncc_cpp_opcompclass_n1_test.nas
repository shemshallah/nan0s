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
.str "struct Base { int b; Base(int a):b(a){} };\nstruct PD : private Base { PD(int a):Base(a){} };\nstruct FAcc { int x; FAcc(int a):x(a){} };\nFAcc& operator+=(FAcc& a, const Base& b){ a.x = a.x + b.b; return a; }\nint main(){ PD p(1); FAcc f(2); f += p; return 0; }\n"

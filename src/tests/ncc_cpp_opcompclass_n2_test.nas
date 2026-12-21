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
.str "struct Base { int b; Base(int a):b(a){} };\nstruct PD : private Base { PD(int a):Base(a){} };\nstruct MAcc { int x; MAcc(int a):x(a){} MAcc& operator+=(const Base& b){ x = x + b.b; return *this; } };\nint main(){ PD p(1); MAcc m(2); m += p; return 0; }\n"

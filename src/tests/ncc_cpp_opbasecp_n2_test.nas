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
.str "struct Base { int b; Base(int a):b(a){} };\nstruct PD : private Base { PD(int a):Base(a){} };\nBase operator++(Base& x, int z){ Base old(x.b); x.b++; return old; }\nint main(){ PD p(1); p++; return 0; }\n"

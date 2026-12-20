.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,@c_src
CALL @ncc_compile
HALT
c_src:
.str "struct Base { int b; Base(int a):b(a){} };\nstruct P : private Base { P(int a):Base(a){} };\nint operator+(const Base& x, int y){ return x.b + y; }\nint main(){ P p(4); return p + 2; }\n"

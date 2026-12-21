.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,@c_src
CALL @ncc_compile
HALT
c_src:
.str "struct Base { int b; Base(int a):b(a){} };\nstruct P : private Base { P(int a):Base(a){} };\nstruct W { int x; W(int a):x(a){} int operator+(const Base& b){ return x + b.b; } };\nint main(){ W w(1); P p(2); return w + p; }\n"

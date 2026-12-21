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
.str "struct B { int v; B(int a):v(a){} };\nstruct A { int a; A(int x):a(x){} explicit operator B(){ return B(a); } };\nstruct W { int w; W(int a):w(a){} W& operator+=(const B& b){ w = w + b.v; return *this; } };\nint main(){ W w(1); A a(2); w += a; return 0; }\n"

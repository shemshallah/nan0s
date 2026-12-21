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
.str "struct B { int v; B():v(0){} int operator+(int y){ return 1000 + v + y; } };\nstruct D : B { D():v(0){} };\nint operator+(D& d, long long y){ return 2000 + d.v + (int)y; }\nint main(){ D d; d.v = 5; int z = d + 1; return z; }\n"

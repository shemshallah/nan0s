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
.str "struct B1 { int v; B1():v(1){} int operator+(long long y){ return 100 + v + (int)y; } };\nstruct B2 { int w; B2():w(2){} int operator+(double y){ return 200 + w + (int)y; } };\nstruct D : B1, B2 { int d; D():d(3){} };\nint main(){ D x; int z = x + 3; return z; }\n"

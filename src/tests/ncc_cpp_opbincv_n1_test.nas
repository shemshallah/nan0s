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
.str "struct E { int x; E():x(0){} explicit operator int(){ return x; } };\nstruct V { int v; V():v(0){} int operator+(int y){ return v + y; } };\nint main(){ V v; v.v = 2; E e; e.x = 3; int z = v + e; return z; }\n"

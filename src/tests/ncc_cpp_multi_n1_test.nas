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
.str "struct A { int x; int fa(){ return 1; } };\nstruct B { int x; int fb(){ return 2; } };\nstruct C : A, B { };\nint main(){ C c; return c.x; }\n"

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
.str "struct A { virtual int f(){ return 1; } };\nstruct B { int g(){ return 2; } };\nstruct C : A, B { };\nint main(){ C c; return 0; }\n"

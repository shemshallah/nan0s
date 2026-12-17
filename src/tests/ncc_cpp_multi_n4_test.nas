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
.str "struct A { int a; };\nstruct B { public: int b; };\nstruct C : A, private B { public: int get(){ return b; } };\nint main(){ C c; return c.b; }\n"

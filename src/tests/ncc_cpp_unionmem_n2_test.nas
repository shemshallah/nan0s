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
.str "union U { int i; char c[4]; };\nstruct S { union U u; int tail; };\nint main(){ struct S s; return s.u.missing; }\n"

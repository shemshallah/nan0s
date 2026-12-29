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
.str "struct O { typedef int I; };\nstruct H { int (O::I::**p)(); };\nint main(){ return 0; }\n"

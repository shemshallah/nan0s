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
.str "struct Outer { int Inner; };\nstruct H { int (Outer::Inner::*p)(); };\nint main(){ return 0; }\n"

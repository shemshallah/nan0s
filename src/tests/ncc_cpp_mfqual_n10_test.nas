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
.str "struct O { struct I { int x; }; };\nint main(){ int O::I::* p = &O::I::f; return 0; }\n"

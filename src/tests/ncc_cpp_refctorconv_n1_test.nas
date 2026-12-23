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
.str "struct C { int v; };\nint main(){ double d=7.5; const C& r = d; return 0; }\n"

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
.str "struct P { int x; };\nint main(){ struct P p; struct P q; p = q + 1; return 0; }\n"

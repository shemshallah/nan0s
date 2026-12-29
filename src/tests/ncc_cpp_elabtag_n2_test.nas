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
.str "struct P { int x; };\nint main(){ { struct P { int y; }; struct P p; p.y=1; } struct P q; q.y=2; return 0; }\n"

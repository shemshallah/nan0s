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
.str "struct C { int x; private: C(int v):x(v){} };\nint main(){ const C& r = 5; return r.x; }\n"

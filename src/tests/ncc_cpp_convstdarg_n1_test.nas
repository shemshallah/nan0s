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
.str "struct C { int v; C(int x):v(x){} };\nint main(){ const C& r = \"no\"; return r.v; }\n"

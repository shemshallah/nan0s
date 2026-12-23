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
.str "struct C { int v; C(int&& r):v(r){} };\nint main(){ int x=7; C c = x; return c.v; }\n"

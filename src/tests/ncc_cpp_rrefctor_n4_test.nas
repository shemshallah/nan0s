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
.str "struct C { int v; C(int&& r):v((int)r){} C(long long&& r):v((int)r+100){} };\nint main(){ C c = 7.5; return c.v; }\n"

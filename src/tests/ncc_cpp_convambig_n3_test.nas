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
.str "struct C { operator double(){ return 1.5; } operator long long(){ return 2; } };\nint g(int x){ return x; }\nint main(){ C c; return g(c); }\n"

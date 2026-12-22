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
.str "struct S { operator int(){ return 2; } operator long long(){ return 2; } };\nint main(){ S s; switch(s){ case 2: return 1; } return 0; }\n"

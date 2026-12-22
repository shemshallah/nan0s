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
.str "struct S { explicit operator int(){ return 1; } };\nint main(){ S s; if (s) return 1; return 0; }\n"

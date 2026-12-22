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
.str "struct S { explicit operator double(){ return 2.5; } };\nint main(){ S s; return (int)(s + 0.5); }\n"

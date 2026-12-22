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
.str "struct E { explicit operator int(){ return 5; } };\nint main(){ E e; int x = e; return x; }\n"

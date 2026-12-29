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
.str "#line 1 \"ncc_input.c\"\nextern \"C\" int printf(const char*,...);\nint main(){ return sizeof(__FILE__) = 3; }\n"

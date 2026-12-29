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
.str "int add(int x){ return x; }\nint main(){ int (*fns[2])(double) = { &add }; return 0; }\n"

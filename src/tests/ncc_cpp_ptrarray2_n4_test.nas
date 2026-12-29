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
.str "using Fn = int (*())[3]; int (*g())[4]; int main(){ Fn* p = &g; return 0; }\n"

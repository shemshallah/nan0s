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
.str "using CPA = int (* const)[3]; int main(){ int m[2][3]; CPA p = m; p = m; return 0; }\n"

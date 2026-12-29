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
.str "int main(){ int m[2][3]; const int (*a[2])[3]; a[0] = m; a[0][0][1] = 5; return 0; }\n"

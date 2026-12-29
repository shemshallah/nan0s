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
.str "int f(int (*p)[3]) { return p[0][0]; }\nint main(){ int m[2][3]; const int (*q)[3] = m; return f(q); }\n"

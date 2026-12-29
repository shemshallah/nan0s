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
.str "int g(int (**)[4]) { return 0; }\nint main(){ int m[2][3]; int (*a[2])[3]; a[0]=m; a[1]=&m[1]; return g(a); }\n"

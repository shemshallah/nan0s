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
.str "int f(int (*)[3]) { return 0; }\nint main() { int a[2][4]; return f(a); }\n"

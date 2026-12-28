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
.str "int g(double x) { return 0; }\nint main() { int (*arr[3])(int); arr[0] = &g; return 0; }\n"

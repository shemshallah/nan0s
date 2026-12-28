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
.str "int g(double x) { return 0; }\nint call(int (*a[3])(int)) { return a[0](1); }\nint main() { int (*arr[3])(double); arr[0]=&g; arr[1]=&g; arr[2]=&g; return call(arr); }\n"

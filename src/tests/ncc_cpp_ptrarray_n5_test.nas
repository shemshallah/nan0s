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
.str "typedef int F3(int (*)[3]);\nint g(int (*)[4]) { return 0; }\nint main() { F3* p = &g; return 0; }\n"

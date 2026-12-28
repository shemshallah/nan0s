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
.str "struct S { int (*fp)(int (*)[3]); };\nint g(int (*)[4]) { return 0; }\nint main() { S s; s.fp = &g; return 0; }\n"

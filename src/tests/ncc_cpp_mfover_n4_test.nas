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
.str "extern \"C\" int printf(const char*,...);\nclass P {\n  int hid(int a){ return a; }\npublic:\n  int hid(int a, int b){ return a + b; }\n};\nint main(){ int (P::*p)(int) = &P::hid; return 0; }\n"

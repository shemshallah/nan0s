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
.str "struct A {\n  int x;\n  A(int a):x(a){}\n  int operator+(int y){ return 1; }\n  int operator+(long long y){ return 2; }\n};\nint main(){ A a(1); double d = 2.5; return a + d; }\n"

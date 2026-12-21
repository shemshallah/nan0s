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
.str "struct C {\n  int x;\n  C(int a):x(a){}\n  int operator+(int y){ return 10 + x + y; }\n  int operator+(long long y){ return 30 + x + (int)y; }\n};\nint main(){ C c(1); double d = 2.5; return c + d; }\n"

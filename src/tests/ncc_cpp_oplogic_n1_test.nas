.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,@c_src
CALL @ncc_compile
HALT
c_src:
.str "struct S {\n  int x;\n  S(int a):x(a){}\nprivate:\n  int operator&&(int y){ return x + y; }\n};\nint main(){ S s(1); return s && 2; }\n"

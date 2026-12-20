.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,@c_src
CALL @ncc_compile
HALT
c_src:
.str "struct V {\n  int x;\n  V(int a):x(a){}\nprivate:\n  V& operator+=(int y){ x = x + y; return *this; }\n};\nint main(){ V v(1); v += 2; return v.x; }\n"

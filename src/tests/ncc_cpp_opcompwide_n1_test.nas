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
.str "struct CM {\n  int x;\n  CM(int a):x(a){}\n  CM& operator+=(double y){ x = x + (int)y; return *this; }\n};\nint main(){ CM a(1); CM b(2); a += b; return 0; }\n"

.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,@c_src
CALL @ncc_compile
HALT
c_src:
.str "struct F {\nprivate:\n  int x;\npublic:\n  F(int a):x(a){}\n};\nint operator+(const F& a, int y){ return a.x + y; }\nint main(){ F f(1); return f + 2; }\n"

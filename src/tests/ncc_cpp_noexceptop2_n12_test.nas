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
.str "struct P { virtual ~P(){} };\nint main(){ P* p = 0; int x = noexcept(typeid(*p + 1)); return x; }\n"
